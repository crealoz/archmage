---
processor: QueueConsumerIntegrity
rules: queueConsumerIntegrity
file_type: xml
sponsors_fixer: no
---

# QueueConsumerIntegrity

## When this fires
`queue_consumer.xml` declares `<consumer name="…" handler="Vendor\Module\Consumer\Foo::execute"/>`
where the handler class or method does not exist. The consumer will fail to boot
on `bin/magento queue:consumers:start`.

## How to confirm
EasyAudit reports a handler only when it finds the class in the scanned code
and no `function <method>(` in that class file. It does not follow `extends`
or `use`.

1. Open the class named in the message and look for the method.
2. Not there: follow `extends` up the chain and open every trait the class
   uses. An inherited method is callable: false positive.
3. Not there either: the finding is real.

A handler whose class is missing altogether is not reported: open the class
of any handler you add or rename.

## Workflow
Read the working method in [`SKILL.md`](../SKILL.md). Then per
finding:

1. `git log --all -- '**/Consumer/Foo.php'` to check whether the class was
   deleted in a refactor.

### Option A — restore
Bring the class/method back. Keep the same FQCN as the declaration expects.

### Option B — remove the dead consumer
If the queue is no longer in use, remove **all** of:
- `<consumer>` from `queue_consumer.xml`
- The matching `<binding>` from `queue_topology.xml` (publisher side)
- Any `<topic>` from `communication.xml` if no publishers remain
- The handler class itself

Failing to clean up the topology will leave RabbitMQ with an orphan binding.

## Integrity check
- Re-run the check to confirm cleared.
- On the target Magento install:
  ```
  bin/magento queue:consumers:list
  bin/magento queue:consumers:start <consumer-name> --max-messages=1
  ```
  The consumer must boot, process zero or one message, exit cleanly.
