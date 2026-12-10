# Known false positives, by EasyAudit version

Check the version first: `<easyaudit> --version`. Every case in the first two
tables is fixed in the EasyAudit CLI version named in its title. On an older
version, the first advice is to upgrade; until then, use the test in the last column to recognise the false
positive, and say which issue it is.

Issue numbers are in `crealoz/easyaudit-cli`.

## Fixed in 2.2.0

| Rule | False positive on 2.1.0 and earlier | Issue | How to recognise it |
|---|---|---|---|
| `sameModulePlugin`, `magentoFrameworkPlugin` | Magento's own `app/etc/di.xml` is reported (`ExecuteCommitCallbacks` on `Magento\Framework\DB\Adapter\AdapterInterface`). | #40 | The file is `app/etc/di.xml` at the project root. Never edit it. |
| `replaceObjectManager` and every rule matching code over several lines | The detection is right, the line is not: a match that spans two lines is reported on line 1. | #39 | The finding is on line 1. Search the file for the pattern the message names (`getInstance`, the class). |
| any rule, merged entries | Detections on consecutive lines merged into one entry repeat the same message once per detection. | #41 | Not a false positive: the text is repeated, the finding is one entry. |

## Fixed in 2.1.0

| Rule | False positive on 2.0.0 and earlier | Issue | How to recognise it |
|---|---|---|---|
| `noProxyUsedForHeavyClasses` | A proxy is declared in `di.xml` and the class is still reported. | #16 | Find `<type name="<class>">` in the module's `di.xml`: an `<argument>` named like the constructor parameter (without `$`) whose value ends with `\Proxy`. |
| `noProxyUsedForHeavyClasses` | A controller that extends an intermediate class of the module is reported. | #18 | Follow `extends` up the chain: it reaches `Magento\Framework\App\Action\Action`, `Magento\Backend\App\Action` or an `Http*ActionInterface`. |
| `noProxyUsedForHeavyClasses` | A cron job class is reported. | #15 | The class is the `instance` of a `<job>` in a `crontab.xml`. |
| `noProxyUsedInCommands` | A proxy is declared without a leading backslash (the Magento convention) and the argument is still reported. | #14 | Same lookup as above, on the command class. |
| `magento.performance.count-on-collection` | `count()` on a collection that is iterated right after. | #19 | In the same function: `foreach (<same variable> as …)` or `<same variable>->getItems()`. |
| `aroundToBeforePlugin` | An around plugin that returns its own result on one branch, without calling `$proceed`. | #20 | A `return` that does not call the callable, placed before the first `$proceed(...)`. |
| `magento.performance.collection-in-loop` | The detection is right, the reported line is not: it is too early in files with docblocks. | #21 | Do not trust the line. Search the enclosing method for `->load(`, `->getById(`, `->getFirstItem()` inside a loop. |
| `repositoryMustUseInterface` | The detection is right, the suggested interface is not, for a repository under `Model\ResourceModel`. | #22 | The message contains `\Api\ResourceModel\`. Drop that segment: `Magento\Customer\Api\CustomerRepositoryInterface`. |
| `specificClassInjection` | ViewModels, option sources, and classes that declare no interface are reported as medium. | #23 | Open the injected class: it implements only `ArgumentInterface`, `OptionSourceInterface` or `Option\ArrayInterface`, or nothing at all. |
| `dataCrunchInPhtml` | `$block->getData('<prefix>_view_model')` is reported. | #25 | The key ends with `view_model` or `viewModel`: the template is getting its ViewModel. |

One false negative was fixed too: on 2.0.0, `noProxyUsedInCommands` could miss
an unproxied dependency of a command whose constructor has no `$name`
parameter, once the other dependencies had a proxy (#17). After an upgrade,
new findings of that rule on unchanged code are expected.

## Still open in 2.2.0

These need your judgement. The playbook of each rule says how to decide.

| Rule | Limit | Where to look |
|---|---|---|
| `specificClassInjection` | A core or third-party class outside the scanned code is reported as medium, "manual verification recommended": EasyAudit cannot know whether an interface exists. | "Classes outside the scanned code" in [`specific-class-injection.md`](playbooks/specific-class-injection.md) |
| `magento.code.hard-written-sql-*` | The rule matches SQL text. It cannot tell an injectable query from one built only from constants and `getTableName()` (#28). Fixed in 2.2.0 for `SELECT`, which is then graded medium in that case; the other sub-rules are not graded. | "Read the query before choosing the fix" in [`hard-written-sql.md`](playbooks/hard-written-sql.md) |
| `useCacheable` | Severity follows the name of the layout handle only. A handle merged into a public page through `<update handle>` is not followed. | "Does the page use Full Page Cache at all?" in [`cacheable.md`](playbooks/cacheable.md) |
| `dataCrunchInPhtml` | `$block->getFormKey()` is reported although it returns a security token, not business data. Debatable; not decided. | — |

## Added in 2.2.0

Four rules do not exist in 2.1.0 or older: `magento.template.unescaped-output`,
`magento.performance.save-in-loop`, `missingForeignKey` and
`highFrequencyObserver`. No finding of these rules on an older version means
the rule did not run, not that the code is clean. After an upgrade, findings
of these rules on unchanged code are expected.

Three of them report on a name or a text pattern and need your judgement on
every finding; each playbook's "How to confirm" says how:

| Rule | Limit | Where to look |
|---|---|---|
| `magento.template.unescaped-output` | A method that returns safe HTML is reported unless its name contains `Html`. | [`unescaped-output.md`](playbooks/unescaped-output.md) |
| `missingForeignKey` | Goes by the column name (`*_id`) and type. An identifier from another system, or a column that refers to several tables, is reported. | [`missing-foreign-key.md`](playbooks/missing-foreign-key.md) |
| `highFrequencyObserver` | An inventory: every observer on a frequent event is listed, cheap or not. | [`high-frequency-observer.md`](playbooks/high-frequency-observer.md) |
