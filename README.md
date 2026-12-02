[![CLLG schema](https://github.com/Biblissima-Textes-Global-Corpora/canonical-latinLit/actions/workflows/schema.yml/badge.svg)](https://github.com/Biblissima-Textes-Global-Corpora/canonical-latinLit/actions/workflows/schema.yml)
[![DOI](https://zenodo.org/badge/36303583.svg)](https://zenodo.org/badge/latestdoi/36303583)
[![Hook Coverage](http://ci.perseids.org/api/hook/v2.0/badges/PerseusDL/canonical-latinLit/coverage.svg)](http://ci.perseids.org/repo/PerseusDL/canonical-latinLit)
[![Hook Texts](http://ci.perseids.org/api/hook/v2.0/badges/PerseusDL/canonical-latinLit/texts.svg)](http://ci.perseids.org/repo/PerseusDL/canonical-latinLit)
[![Hook Metadata](http://ci.perseids.org/api/hook/v2.0/badges/PerseusDL/canonical-latinLit/metadata.svg)](http://ci.perseids.org/repo/PerseusDL/canonical-latinLit)
[![Total words](http://ci.perseids.org/api/hook/v2.0/badges/PerseusDL/canonical-latinLit/words.svg)](http://ci.perseids.org/repo/PerseusDL/canonical-latinLit)
[![Latin Words](http://ci.perseids.org/api/hook/v2.0/badges/PerseusDL/canonical-latinLit/words.svg?lang=lat)](http://ci.perseids.org/repo/PerseusDL/canonical-latinLit)

Canonical - Latin Literature
=========

This will be the base repo for all text and annotation data published in the PDL. Please note: this is a work in progress. Not all headers have been checked for accuracy. Changes may be made at any time to any files and data.

**Please [read the Wiki](https://github.com/PerseusDL/canonical-latinLit/wiki) for information on contacting us and submitting corrections, etc.**

Tufts University holds the overall copyright to the Perseus Digital Library; the materials therein 
(including all texts, translations, images, descriptions, drawings, etc.) are provided for the 
personal use of students, scholars, and the public. 

Materials within the Perseus DL have varying copyright status: please contact the project for more information 
about a specific component or object.  Copyright is protected by the copyright laws of the United States and 
the Universal Copyright Convention. 

Unless otherwise indicated, all contents of this repository are licensed under a 
Creative Commons Attribution-ShareAlike 4.0 International License. You must  offer Perseus
any modifications you make. Perseus provides credit for all accepted changes.

# Installing on exist-db

- Install `ant`
- Run `ant` at the root of this repository.
- In the package manager of your existDB install, select your .xar file and upload it.
- You have now the Perseus Canonical Latin Lit installed in your repository.

CLLG schema
-----------

`schema/cllg-tei.rng` is the CLLG TEI schema. The Perseus editions do not validate against it as they are (header elements such as `sponsor`/`authority`, `q`, `reg`, `add`...), so `xsl/cllg-tei-fixup.xsl` (XSLT 2.0) turns an edition into a valid one **without changing its text or its citations**: information is moved or re-typed (`q` to `quote`, `reg` to `seg type="reg"`, `sponsor` to `respStmt`, `editorialDecl` to `encodingDesc/p`...), never dropped. The XSL is not applied to the files of this repository; it is meant for a third-party pipeline:

    saxon -xsl:xsl/cllg-tei-fixup.xsl -s:data/phi0690/phi003/phi0690.phi003.perseus-lat2.xml -o:fixed.xml

`tests/` checks, on a temporary copy of every Latin edition of `canonical-latinLit.xml`, that the result is valid (RelaxNG and the CLLG Schematron rules), that the text and the Dapytains references are unchanged, and that a second pass changes nothing:

    pip install saxonche lxml pytest dapytains==1.0.0rc4
    pytest tests/
