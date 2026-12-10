---
processor: XmlSchemaValidation
rules: xmlSchemaValidation
file_type: xml
sponsors_fixer: no
---

# XmlSchemaValidation

## When this fires
An XML configuration or layout file (`di.xml`, `module.xml`, `db_schema.xml`,
`system.xml`, layout, `ui_component`, ...) is not well-formed, or does not
validate against the XSD Magento uses for it: an element in the wrong place, a
duplicate key, an attribute value outside its pattern. Magento validates these
files itself, so the error shows up at `setup:upgrade`, config load or render.

Sponsors edition only. Without it, validate the file yourself (below).

## How to confirm
EasyAudit resolves the `urn:magento:` schema named in `xsi:noNamespaceSchemaLocation`
against the Magento install (`vendor/` of the project, or `--magento-root`). When
the declaration is missing or wrong, it uses the schema Magento uses for that file
name, and says so in a `note`: "Declared schema ... does not exist. Magento
validates this file against ...". For `system.xml`, `widget.xml` and others it uses
the per-file `_file.xsd`, as Magento does.

1. Read the message: it names the element, the attribute and what is accepted.
2. "Declared schema does not exist" (`note`): the URN is misspelled
   (`Magento_Csp/etc/` instead of `Magento_Csp:etc/`). Magento validates the
   file anyway; fix the URN.
3. A violation in a layout file of a theme: Magento validates layouts only in
   developer mode, so production may look fine. Still a true positive.
4. "N file(s) not validated, schema not found" in the console: no Magento
   install was found, or the module that owns the XSD is not installed. Those
   files were not judged.

Without EasyAudit, validate one file with the XSD of the install:
`xmllint --noout --schema vendor/magento/<module>/etc/<schema>.xsd <file>`.
`urn:` includes inside Magento XSDs may not resolve with `xmllint`; then rely on
`bin/magento setup:upgrade` or the page render in developer mode, run by the user.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per finding:

- **Element not expected / wrong order**: move it where the XSD allows it
  (`<sequence>` inside `<module>` in `module.xml`; `referenceBlock` inside
  `<body>` in a page layout).
- **Duplicate key** (two `<type name="X">` in one `di.xml`, two `<block name="Y">`
  in one layout): merge the two declarations into one.
- **Pattern violation** (`htmlClass` with Tailwind characters such as `!` or `:`):
  the value cannot stay in that attribute. Move the classes to the template, or
  to a wrapper block.
- **Not well-formed**: fix the syntax first; nothing else is checked until then.

## Integrity check
- Re-run the scan, or `xmllint`: the finding is gone.
- On the target install, the user runs `bin/magento setup:upgrade` (config files)
  or opens the page in developer mode (layouts).
