<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:frmwrk="Corel Framework Data" exclude-result-prefixes="frmwrk">
<xsl:output method="xml" encoding="UTF-8" indent="yes"/>
<frmwrk:uiconfig><frmwrk:applicationInfo userConfiguration="true"/></frmwrk:uiconfig>
<xsl:template match="node()|@*"><xsl:copy><xsl:apply-templates select="node()|@*"/></xsl:copy></xsl:template>
<xsl:template match="uiConfig/items"><xsl:copy><xsl:apply-templates select="node()|@*"/>
<itemData guid="f7556865-ab85-4fa7-a854-da48301c5740" type="checkButton" check="*Docker('5bf2cbd2-1275-434f-a287-a7cbeb94aae7')" dynamicCategory="2cc24a3e-fe24-4708-9a74-9c75406eebcd" userCaption="CDRnBRIDGE" noBmpOnMenu="true" enable="true"/>
<itemData guid="1947d683-a6da-4a93-b01d-851fc3a91642" type="wpfhost" hostedType="Addons\CDRnBRIDGE\CDRnBRIDGE.Addon.dll,CDRnBRIDGE.DockerUI" enable="true"/>
</xsl:copy></xsl:template>
<xsl:template match="uiConfig/dockers"><xsl:copy><xsl:apply-templates select="node()|@*"/>
<dockerData guid="5bf2cbd2-1275-434f-a287-a7cbeb94aae7" userCaption="CDRnBRIDGE" wantReturn="true" focusStyle="noThrow"><container><item dock="fill" margin="0,0,0,0" guidRef="1947d683-a6da-4a93-b01d-851fc3a91642"/></container></dockerData>
</xsl:copy></xsl:template></xsl:stylesheet>