#include <windows.h>
#include <commdlg.h>
#include <comdef.h>
#include <string>
#include <fstream>
#include <filesystem>
#include <stdexcept>
#include <new>
#import "VGCoreAuto.tlb" rename("GetCommandLine", "VGGetCommandLine") rename("CopyFile", "VGCopyFile") rename("FindWindow", "VGFindWindow") rename("GetObject", "VGGetObject")
namespace fs=std::filesystem;
static HMODULE module;
static VGCore::IVGApplication* currentApp=nullptr;
static void log(const std::wstring& s) noexcept { try { wchar_t p[32768]; if(!GetEnvironmentVariableW(L"LOCALAPPDATA",p,32768)) return; fs::path d=fs::path(p)/L"CDRnBRIDGE"; fs::create_directories(d); std::wofstream f(d/L"startup.log",std::ios::app); SYSTEMTIME t{}; GetSystemTime(&t); f<<t.wYear<<L"-"<<t.wMonth<<L"-"<<t.wDay<<L"T"<<t.wHour<<L":"<<t.wMinute<<L":"<<t.wSecond<<L"Z [PID="<<GetCurrentProcessId()<<L"] "<<s<<L"\n"; }catch(...){} }
// Use explicit wide Win32 API, independent of TCHAR build settings.
static void logComError(const _com_error& e) noexcept {
 try {
  wchar_t message[1024] = {};
  const DWORD code = static_cast<DWORD>(e.Error());
  FormatMessageW(FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS,
                 nullptr, code, 0, message, 1024, nullptr);
  log(std::wstring(L"COM HRESULT ") + std::to_wstring(code) + L": " + message);
 } catch (...) {}
}
static fs::path home(){wchar_t p[32768]; GetModuleFileNameW(module,p,32768);return fs::path(p).parent_path();}
class Plugin final: public VGCore::IVGAppPlugin {
 LONG refs=1; VGCore::IVGApplicationPtr app;
 public:
 HRESULT STDMETHODCALLTYPE QueryInterface(REFIID id,void** out) override {if(!out)return E_POINTER;*out=nullptr;if(id==IID_IUnknown||id==IID_IDispatch||id==__uuidof(VGCore::IVGAppPlugin)){*out=static_cast<VGCore::IVGAppPlugin*>(this);AddRef();return S_OK;}return E_NOINTERFACE;}
 ULONG STDMETHODCALLTYPE AddRef() override{return InterlockedIncrement(&refs);} ULONG STDMETHODCALLTYPE Release() override{auto n=InterlockedDecrement(&refs);if(!n)delete this;return n;}
 HRESULT STDMETHODCALLTYPE GetTypeInfoCount(UINT* n) override{if(!n)return E_POINTER;*n=0;return S_OK;} HRESULT STDMETHODCALLTYPE GetTypeInfo(UINT,LCID,ITypeInfo**) override{return E_NOTIMPL;} HRESULT STDMETHODCALLTYPE GetIDsOfNames(REFIID,LPOLESTR*,UINT,LCID,DISPID*) override{return DISP_E_UNKNOWNNAME;}
 HRESULT STDMETHODCALLTYPE Invoke(DISPID,REFIID,LCID,WORD,DISPPARAMS*,VARIANT*,EXCEPINFO*,UINT*) override {return S_OK;}
 HRESULT STDMETHODCALLTYPE raw_OnLoad(VGCore::IVGApplication* a) override {app=a;currentApp=a;log(L"OnLoad");return S_OK;}
 HRESULT STDMETHODCALLTYPE raw_StartSession() override {
  log(L"CDRnBRIDGE 0.7.2 | TraceDraw engine | StartSession");
  try {
   auto fw=app->FrameWork;
   _bstr_t id(L"5bf2cbd2-1275-434f-a287-a7cbeb94aae7");
   try {fw->ShowDocker(id); if(fw->IsDockerVisible(id)){log(L"Existing docker visible");return S_OK;}} catch(const _com_error& e){logComError(e);}
   try {fw->AddDocker(id,_bstr_t(L"CDRnBRIDGE.DockerUI"),_bstr_t((home()/L"CDRnBRIDGE.Addon.dll").c_str()));log(L"AddDocker returned");} catch(const _com_error& e){logComError(e);}
   fw->ShowDocker(id);
   log(fw->IsDockerVisible(id)?L"Docker visible":L"Docker not visible");
  }catch(const _com_error& e){logComError(e);}catch(...){log(L"Startup exception");}
  return S_OK;
 }
 HRESULT STDMETHODCALLTYPE raw_StopSession() override {log(L"StopSession");return S_OK;}
 HRESULT STDMETHODCALLTYPE raw_OnUnload() override {currentApp=nullptr;app=nullptr;log(L"OnUnload");return S_OK;}

};
BOOL WINAPI DllMain(HINSTANCE h,DWORD reason,LPVOID){if(reason==DLL_PROCESS_ATTACH)module=h;return TRUE;}
extern "C" __declspec(dllexport) DWORD APIENTRY AttachPlugin(VGCore::IVGAppPlugin** out){if(!out)return 0;*out=new(std::nothrow) Plugin;log(L"AttachPlugin");return *out?0x100:0;}


// Automation properties queried by name to avoid SDK-specific collection wrapper syntax.
static _variant_t property(IDispatch* obj, const wchar_t* name, VARIANT* arg=nullptr) {
 if(!obj) throw std::runtime_error("Null automation object");
 LPOLESTR n=const_cast<LPOLESTR>(name); DISPID id; HRESULT hr=obj->GetIDsOfNames(IID_NULL,&n,1,LOCALE_USER_DEFAULT,&id);
 if(FAILED(hr)) _com_issue_error(hr);
 DISPPARAMS dp={arg,nullptr,arg?1u:0u,0}; _variant_t result;
 hr=obj->Invoke(id,IID_NULL,LOCALE_USER_DEFAULT,DISPATCH_PROPERTYGET|(arg?DISPATCH_METHOD:0),&dp,&result,nullptr,nullptr);
 if(FAILED(hr)) _com_issue_error(hr); return result;
}
static IDispatch* dispatch(const _variant_t& v) { if(v.vt!=VT_DISPATCH||!v.pdispVal) throw std::runtime_error("Expected dispatch");return v.pdispVal; }
static long count(IDispatch* obj){auto v=property(obj,L"Count");v.ChangeType(VT_I4);return v.lVal;}
extern "C" __declspec(dllexport) HRESULT WINAPI BridgeOpenFullDocument(const wchar_t* path, long* pageCount, long* shapeCount){
 if(!currentApp||!path||!pageCount||!shapeCount) return E_POINTER;
 *pageCount=-1;*shapeCount=-1;
 try {
  VGCore::IVGApplicationPtr a(currentApp);auto doc=a->OpenDocument(_bstr_t(path),0);
  if(!doc)return E_FAIL;
  // Keep the opened document as its own tab; never create a blank canvas.
  try {
   auto pages=property(static_cast<IDispatch*>(doc.GetInterfacePtr()),L"Pages");
   *pageCount=count(dispatch(pages)); long total=0;
   for(long i=1;i<=*pageCount;i++){
    _variant_t index(i);auto page=property(dispatch(pages),L"Item",&index);
    auto shapes=property(dispatch(page),L"Shapes");total+=count(dispatch(shapes));
   }
   *shapeCount=total;
  }catch(const _com_error& e){logComError(e);}catch(...){log(L"Document validation failed");}
  log(L"OpenDocument returned document | pages="+std::to_wstring(*pageCount)+L" | top-level shapes="+std::to_wstring(*shapeCount));
  return S_OK;
 }catch(const _com_error& e){logComError(e);return e.Error();}catch(...){return E_FAIL;}
}
