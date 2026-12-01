using System;
using System.IO;
using System.Diagnostics;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using Microsoft.Win32;
namespace CDRnBRIDGE {
 public class DockerUI : UserControl {
  static readonly string Home=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"CDRnBRIDGE");
  static readonly string Logs=Path.Combine(Home,"logs");
  static readonly string Session=Path.Combine(Logs,"bridge-"+DateTime.UtcNow.ToString("yyyyMMdd-HHmmssfff")+"-"+Process.GetCurrentProcess().Id+"-"+Guid.NewGuid().ToString("N")+".log");
  static readonly object LogLock=new object();
  [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern IntPtr GetModuleHandle(string name);
  [DllImport("kernel32.dll", CharSet=CharSet.Ansi, ExactSpelling=true)] static extern IntPtr GetProcAddress(IntPtr module,string name);
  [UnmanagedFunctionPointer(CallingConvention.StdCall,CharSet=CharSet.Unicode)] delegate int OpenNative([MarshalAs(UnmanagedType.LPWStr)] string path, out int pages, out int shapes);
  TextBlock status, logState; TextBox viewer; Button openButton; string operation="session";
  static string Log(string id,string stage,string message){
   string line=DateTime.UtcNow.ToString("o")+" ["+id+"] ["+stage+"] "+message;
   try{lock(LogLock){Directory.CreateDirectory(Logs);File.AppendAllText(Session,line+Environment.NewLine);}}catch(Exception e){return "Log write failed: "+e.Message;}
   return null;
  }
  void RefreshLog(){try{lock(LogLock){viewer.Text=File.Exists(Session)?File.ReadAllText(Session):"No session log available.";}viewer.ScrollToEnd();}catch(Exception e){logState.Text="Log read failed: "+e.Message;}}
  void Note(string stage,string s){status.Text=s;string err=Log(operation,stage,s);if(err!=null)logState.Text=err;RefreshLog();}
  static string Quote(string s){return "\""+s+"\"";}
  static string ConvertFile(string exe,string input,string output,int version,string id){
   var timer=Stopwatch.StartNew();
   var psi=new ProcessStartInfo(exe,Quote(input)+" "+Quote(output)+" "+version){UseShellExecute=false,CreateNoWindow=true,RedirectStandardOutput=true,RedirectStandardError=true};
   using(var p=Process.Start(psi)){
    Log(id,"ENGINE","Started PID="+p.Id+" target="+version);
    var stdout=p.StandardOutput.ReadToEndAsync();var stderr=p.StandardError.ReadToEndAsync();
    if(!p.WaitForExit(300000)){try{p.Kill();p.WaitForExit(5000);}catch{}Log(id,"TIMEOUT","Engine exceeded 300 seconds.");throw new IOException("TraceDraw engine timed out.");}
    Task.WaitAll(stdout,stderr);string report=stdout.Result+Environment.NewLine+stderr.Result;
    // Upstream diagnostic messages may contain private names or paths. Keep logs local.
    foreach(string line in stdout.Result.Split(new[]{'\r','\n'},StringSplitOptions.RemoveEmptyEntries))Log(id,"STDOUT",line);
    foreach(string line in stderr.Result.Split(new[]{'\r','\n'},StringSplitOptions.RemoveEmptyEntries))Log(id,"STDERR",line);
    Log(id,"ENGINE","Exit="+p.ExitCode+" elapsed_ms="+timer.ElapsedMilliseconds+" output_exists="+File.Exists(output));
    if(p.ExitCode!=0||!File.Exists(output))throw new IOException("TraceDraw engine failed (exit "+p.ExitCode+"). See session log.");
    return report;
   }
  }
  async void OpenClick(object sender,RoutedEventArgs args){
   var picker=new OpenFileDialog{Filter="CorelDRAW (*.cdr)|*.cdr",CheckFileExists=true};if(picker.ShowDialog()!=true)return;
   string input=picker.FileName;string dir=Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);
   string exe=Path.Combine(dir,"engine","cdrnbridge_engine.exe");string temp=null;
   openButton.IsEnabled=false;operation=Guid.NewGuid().ToString("N");string id=operation;var timer=Stopwatch.StartNew();
   try{
    Note("BEGIN","Selected CDR; input_bytes="+new FileInfo(input).Length);
    if(!File.Exists(exe))throw new IOException("TraceDraw engine missing. Reinstall with Rust build enabled.");
    var info=Process.GetCurrentProcess().MainModule.FileVersionInfo;int host=info.FileMajorPart;
    if(host<7)throw new IOException("Cannot detect a supported Corel host version.");
    int target=Math.Min(host,27);Note("HOST","Corel executable version="+info.FileVersion+" target="+target);
    var h=GetModuleHandle(Path.Combine(dir,"CDRnBRIDGE.cpg"));if(h==IntPtr.Zero)h=GetModuleHandle("CDRnBRIDGE.cpg");
    if(h==IntPtr.Zero)throw new IOException("Native host not loaded. Restart CorelDRAW.");
    var f=GetProcAddress(h,"BridgeOpenFullDocument");if(f==IntPtr.Zero)throw new IOException("Native host mismatch.");
    var open=(OpenNative)Marshal.GetDelegateForFunctionPointer(f,typeof(OpenNative));
    temp=Path.Combine(Path.GetTempPath(),"CDRnBRIDGE-"+Guid.NewGuid().ToString("N"));Directory.CreateDirectory(temp);
    string output=Path.Combine(temp,Path.GetFileName(input));
    Note("DECODE","Decoding with independent TraceDraw engine; target v"+target+"...");
    string report=await Task.Run(()=>ConvertFile(exe,input,output,target,id));RefreshLog();
    if(report.IndexOf("warning:",StringComparison.OrdinalIgnoreCase)>=0){Note("WARNING","TraceDraw reported warnings; awaiting confirmation.");if(MessageBox.Show("TraceDraw reported warnings. Some features may differ. See session log. Open anyway?","CDRnBRIDGE",MessageBoxButton.YesNo,MessageBoxImage.Warning)!=MessageBoxResult.Yes){Note("CANCELLED","Reader/writer warnings. Original unchanged.");return;}}
    Note("OPEN","Calling native OpenDocument; output_bytes="+new FileInfo(output).Length);
    int pages,shapes;int hr=open(output,out pages,out shapes);
    Note("NATIVE","HRESULT=0x"+hr.ToString("X8")+" pages="+pages+" top_level_shapes="+shapes);
    if(hr<0)throw new IOException("Corel rejected TraceDraw-written document: 0x"+hr.ToString("X8"));
    if(pages<1||shapes<1){Note("UNVERIFIED","Opened but empty/unverified: pages="+pages+", shapes="+shapes+". Do not overwrite original.");return;}
    Note("OPENED","Opened new document tab: "+pages+" page(s), "+shapes+" top-level shapes. Verify all content; use Save As to a NEW path. Original unchanged.");
   }catch(Exception e){Log(id,"EXCEPTION",e.ToString());Note("ERROR",e.Message);}finally{if(temp!=null){try{Directory.Delete(temp,true);Log(id,"CLEANUP","Temporary directory removed.");}catch(Exception e){Log(id,"CLEANUP_FAILED",temp+" | "+e.Message);status.Text+=" | Temporary cleanup failed; see log.";}}Log(id,"END","elapsed_ms="+timer.ElapsedMilliseconds);RefreshLog();openButton.IsEnabled=true;operation="session";}
  }
  Button Action(string title,RoutedEventHandler handler){var b=new Button{Content=title,Margin=new Thickness(0,3,0,0),Padding=new Thickness(4)};b.Click+=handler;return b;}
  public DockerUI(){var p=new StackPanel{Margin=new Thickness(12)};p.Children.Add(new TextBlock{Text="CDRnBRIDGE",FontSize=24,FontWeight=FontWeights.Bold});p.Children.Add(new TextBlock{Text="0.7.2 | TraceDraw + diagnostics",TextWrapping=TextWrapping.Wrap});openButton=Action("Open newer CDR",OpenClick);p.Children.Add(openButton);status=new TextBlock{Text="Ready. Open a CDR and verify the result before Save As.",TextWrapping=TextWrapping.Wrap,Margin=new Thickness(0,12,0,0)};p.Children.Add(status);
   p.Children.Add(new TextBlock{Text="SESSION LOG (local only)",Margin=new Thickness(0,12,0,2)});
   logState=new TextBlock{Text="Logs may include private paths. Review before sharing.",TextWrapping=TextWrapping.Wrap};p.Children.Add(logState);
   viewer=new TextBox{IsReadOnly=true,AcceptsReturn=true,TextWrapping=TextWrapping.Wrap,VerticalScrollBarVisibility=ScrollBarVisibility.Auto,Height=200,FontFamily=new System.Windows.Media.FontFamily("Consolas"),FontSize=11};p.Children.Add(viewer);
   p.Children.Add(Action("Refresh log",(s,e)=>RefreshLog()));
   p.Children.Add(Action("Copy session log",(s,e)=>{try{RefreshLog();Clipboard.SetText(viewer.Text);logState.Text="Copied. Redact private details before sharing.";}catch(Exception x){logState.Text=x.Message;}}));
   p.Children.Add(Action("Open log folder",(s,e)=>{try{Directory.CreateDirectory(Logs);Process.Start("explorer.exe",Quote(Logs));}catch(Exception x){logState.Text=x.Message;}}));
   Content=new ScrollViewer{Content=p,VerticalScrollBarVisibility=ScrollBarVisibility.Auto};
   Note("SESSION","CDRnBRIDGE 0.7.2 | TraceDraw e0b22bb | PID="+Process.GetCurrentProcess().Id);
  }
 }
}
