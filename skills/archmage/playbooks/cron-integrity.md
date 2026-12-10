---
processor: CronIntegrity
rules: cronIntegrity
file_type: xml
sponsors_fixer: no
---

# CronIntegrity

## When this fires
`crontab.xml` declares `<job instance="Vendor\Module\Cron\Foo" method="execute">`
where the class or method does not exist in the project. The job will fail
silently in production every time cron tries to run it.

## How to confirm
EasyAudit reports a job only when it finds the class in the scanned code and
no `function <method>(` in that class file. It does not follow `extends` or
`use`.

1. Open the class named in the message and look for the method.
2. Not there: follow `extends` up the chain and open every trait the class
   uses. A method inherited from a parent or brought by a trait is callable:
   false positive.
3. Not there either: the finding is real.

A job whose class is missing altogether is not reported. Do not read a clean
scan as proof that every `instance` exists: open the class of any job you add
or rename.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding:

1. Decide: was the class/method **deleted in a refactor** or **never
   existed**?
   - `git log --all -- '**/Cron/Foo.php'` to check history.
2. **Restore** if the deletion was accidental — bring the class/method back.
3. **Remove the orphan `<job>`** if the cron has been dead for >1 release:
   ```xml
   <!-- delete the <job id="vendor_module_foo" …> node entirely -->
   ```
4. If only the *method* is missing but the class exists: add the method (it's
   conventionally `public function execute(): void`).

## Integrity check
- Re-run the check to confirm the finding cleared.
- On the target Magento install:
  ```
  bin/magento cron:run
  tail -n 100 var/log/cron.log
  ```
  Confirm no errors mentioning the job id.
