<?xml version="1.0" encoding="UTF-8"?>
<!--
  cllg-tei-fixup.xsl - makes a Perseus latinLit edition valid against schema/cllg-tei.rng (CLLG TEI subset).

  XSLT 2.0 (Saxon-HE). Idempotent. Never changes the text nor the citation paths (@n / div nesting used by citeStructure);
  information in elements the schema forbids is moved, not dropped.

    saxon -xsl:xsl/cllg-tei-fixup.xsl -s:edition.xml -o:fixed.xml
-->
<xsl:stylesheet version="2.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns="http://www.tei-c.org/ns/1.0"
  xmlns:tei="http://www.tei-c.org/ns/1.0" exclude-result-prefixes="xs tei">

  <xsl:output method="xml" encoding="UTF-8" indent="no"/>

  <xsl:template match="@* | node()">
    <xsl:copy><xsl:apply-templates select="@* | node()"/></xsl:copy>
  </xsl:template>

  <!-- ===== attributes ===== -->
  <xsl:template match="tei:teiHeader/@status"/>
  <xsl:template match="@id[not(parent::tei:language)]"><xsl:attribute name="xml:id" select="."/></xsl:template>
  <xsl:template match="@lang">
    <xsl:attribute name="xml:lang" select="if (. = 'greek') then 'grc' else if (. = 'latin') then 'lat' else if (. = 'english') then 'eng' else ."/>
  </xsl:template>
  <!-- milestone/@unit is a single token; the units named in citeStructure/@match follow -->
  <xsl:template match="tei:milestone/@unit[matches(., '\s')]"><xsl:attribute name="unit" select="translate(normalize-space(.), ' ', '-')"/></xsl:template>
  <xsl:template match="tei:citeStructure/@match[matches(., '@unit\s*=\s*.[^\x27]*\s')]">
    <xsl:attribute name="match">
      <xsl:analyze-string select="." regex="(@unit\s*=\s*')([^']*)(')">
        <xsl:matching-substring><xsl:value-of select="concat(regex-group(1), translate(normalize-space(regex-group(2)), ' ', '-'), regex-group(3))"/></xsl:matching-substring>
        <xsl:non-matching-substring><xsl:value-of select="."/></xsl:non-matching-substring>
      </xsl:analyze-string>
    </xsl:attribute>
  </xsl:template>
  <!-- W3C dates need a four-digit year -->
  <xsl:template match="@when[matches(., '^\d{1,3}$')] | @notBefore[matches(., '^\d{1,3}$')] | @notAfter[matches(., '^\d{1,3}$')]
                       | @from[matches(., '^\d{1,3}$')] | @to[matches(., '^\d{1,3}$')]">
    <xsl:attribute name="{name()}" select="format-number(xs:integer(.), '0000')"/>
  </xsl:template>
  <xsl:template match="tei:language/@id"><xsl:attribute name="ident" select="."/></xsl:template>
  
  <!-- ===== titleStmt: sponsor -> respStmt ===== -->
  <xsl:template match="tei:titleStmt/tei:sponsor">
    <respStmt><resp>Sponsor</resp><orgName><xsl:apply-templates select="node()"/></orgName></respStmt>
  </xsl:template>
  <!-- the schema wants titles first, then responsibilities -->
  <xsl:template match="tei:titleStmt">
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:apply-templates select="tei:title"/>
      <xsl:apply-templates select="* except tei:title"/>
    </xsl:copy>
  </xsl:template>

  <!-- ===== publicationStmt: authority -> publisher, publishers first ===== -->
  <xsl:template match="tei:publicationStmt[tei:authority or tei:publisher]">
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:apply-templates select="tei:publisher"/>
      <xsl:for-each select="tei:authority[not(normalize-space(.) = ../tei:publisher/normalize-space(.))]">
        <publisher><xsl:apply-templates select="@*|node()"/></publisher>
      </xsl:for-each>
      <xsl:apply-templates select="* except (tei:publisher, tei:authority)"/>
    </xsl:copy>
  </xsl:template>

  <!-- ===== fileDesc: notesStmt / editionStmt are not allowed; keep their content in encodingDesc ===== -->
  <xsl:template match="tei:fileDesc/tei:notesStmt | tei:fileDesc/tei:editionStmt"/>
  <xsl:template match="tei:encodingDesc/tei:editorialDecl"/>

  <xsl:template match="tei:teiHeader[not(tei:encodingDesc)]/tei:fileDesc" priority="2">
    <xsl:next-match/>
    <encodingDesc><xsl:call-template name="moved-notes"/></encodingDesc>
  </xsl:template>
  <xsl:template match="tei:encodingDesc">
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:call-template name="moved-notes"/>
      <xsl:apply-templates select="node()"/>
    </xsl:copy>
  </xsl:template>
  <xsl:template name="moved-notes">
    <xsl:variable name="hdr" select="ancestor-or-self::tei:teiHeader | self::tei:fileDesc/parent::tei:teiHeader"/>
    <xsl:for-each select="$hdr/tei:fileDesc/tei:notesStmt/tei:note | $hdr/tei:fileDesc/tei:editionStmt/*
                          | $hdr/tei:encodingDesc/tei:editorialDecl/*">
      <xsl:choose>
        <xsl:when test="self::tei:p"><xsl:apply-templates select="."/></xsl:when>
        <xsl:when test="tei:p"><xsl:apply-templates select="tei:p"/></xsl:when>
        <xsl:otherwise><p><xsl:apply-templates select="@xml:lang | node()"/></p></xsl:otherwise>
      </xsl:choose>
    </xsl:for-each>
  </xsl:template>

  <!-- ===== sourceDesc: either only p, or only bibl-like ===== -->
  <xsl:template match="tei:sourceDesc[tei:p and (* except tei:p)]/tei:p">
    <bibl><xsl:apply-templates select="@*|node()"/></bibl>
  </xsl:template>

  <!-- monogr: edition is not allowed; kept as a trailing biblScope (the schema's imprint cannot follow it) -->
  <xsl:template match="tei:monogr[tei:edition]">
    <xsl:copy><xsl:apply-templates select="@*"/>
      <xsl:apply-templates select="* except tei:edition"/>
      <xsl:for-each select="tei:edition"><biblScope><xsl:apply-templates select="node()"/></biblScope></xsl:for-each>
    </xsl:copy>
  </xsl:template>
  <!-- change keeps phrase content only -->
  <xsl:template match="tei:change/tei:respStmt | tei:change/tei:item | tei:change//tei:resp">
    <seg type="{local-name()}"><xsl:apply-templates select="node()"/></seg>
  </xsl:template>

  <!-- ===== sourceDesc/listBibl is not allowed: keep the bibl children ===== -->
  <xsl:template match="tei:sourceDesc/tei:listBibl"><xsl:apply-templates select="node()"/></xsl:template>

  <!-- ===== body: elements the schema does not know, mapped without losing text or markup ===== -->
  <xsl:template name="keep-attrs">
    <xsl:copy-of select="@xml:id | @xml:lang | @n | @rend"/>
    <xsl:if test="@lang"><xsl:attribute name="xml:lang" select="@lang"/></xsl:if>
  </xsl:template>

  <xsl:template match="tei:q | tei:said">
    <quote>
      <xsl:call-template name="keep-attrs"/>
      <xsl:copy-of select="@type"/>
      <xsl:if test="self::tei:said"><xsl:attribute name="type" select="'said'"/></xsl:if>
      <xsl:apply-templates select="node()"/>
    </quote>
  </xsl:template>
  <xsl:template match="tei:emph">
    <hi><xsl:call-template name="keep-attrs"/><xsl:apply-templates select="node()"/></hi>
  </xsl:template>
  <xsl:template match="tei:forename | tei:surname | tei:addName | tei:genName">
    <name type="{local-name()}"><xsl:call-template name="keep-attrs"/>
      <xsl:if test="@full"><xsl:attribute name="subtype" select="@full"/></xsl:if>
      <xsl:apply-templates select="node()"/></name>
  </xsl:template>
  <xsl:template match="tei:placeName">
    <name type="place"><xsl:call-template name="keep-attrs"/><xsl:copy-of select="@key"/><xsl:apply-templates select="node()"/></name>
  </xsl:template>
  <xsl:template match="tei:stage[parent::tei:div or parent::tei:sp]">
    <p rend="stage"><xsl:apply-templates select="@xml:id | @n | node()"/></p>
  </xsl:template>
  <xsl:template match="tei:docAuthor"><head type="docAuthor"><xsl:apply-templates select="node()"/></head></xsl:template>
  <!-- gap/@reason is a closed list in the schema; "ellipsis" (the dots stay in @rend) is an editorial omission -->
  <xsl:template match="tei:gap/@reason[. = 'ellipsis']"><xsl:attribute name="reason" select="'omitted'"/></xsl:template>
  <!-- a citation directly under a div (no paragraph around it) -->
  <xsl:template match="tei:cit[parent::tei:div]"><p rend="cit"><xsl:apply-templates select="node()"/></p></xsl:template>
  <!-- floatingText is not in the schema: it sits inside a p, so its block structure is flattened to typed segs -->
  <xsl:template match="tei:floatingText | tei:floatingText//*[self::tei:text or self::tei:body or self::tei:div or self::tei:p or self::tei:opener
                       or self::tei:closer or self::tei:head or self::tei:l or self::tei:lg or self::tei:salute or self::tei:dateline]">
    <seg type="{local-name()}"><xsl:call-template name="keep-attrs"/><xsl:apply-templates select="node()"/></seg>
  </xsl:template>
  <!-- everything else the schema lacks becomes a typed seg -->
  <xsl:template match="tei:reg | tei:orig | tei:sic | tei:corr | tei:choice | tei:add | tei:expan | tei:ex | tei:w
                       | tei:app | tei:lem | tei:rdg | tei:cit | tei:gloss | tei:lemma | tei:term | tei:desc | tei:punctuation">
    <seg type="{local-name()}"><xsl:call-template name="keep-attrs"/><xsl:apply-templates select="node()"/></seg>
  </xsl:template>
</xsl:stylesheet>
