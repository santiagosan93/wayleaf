---
paths:
  - "app/models/**"
  - "app/services/**"
---

# Models and services

## Check, then write, under a lock

When a write depends on the record's current state, put the check and the write in a small private method that starts with a guard clause, and call it inside `with_lock`. The lock makes a second request wait and then see fresh data. Don't claim one record with `where(id: id).update_all(...)` and a count of the rows.

```ruby
def request_retry!
  queue_retry if with_lock { claim_retry }
end

private

  def claim_retry
    return if !refused? || being_retried?

    update!(retry_token: SecureRandom.uuid, retry_started_at: Time.current, retry_outcome: nil)
  end
```

- Queue jobs and call AI providers after the lock is released, never inside it.
- `with_lock` reloads the record. It raises `RecordNotFound` when the record is gone, so the caller answers with a gone notice. It also forgets loaded associations, so take what the page still needs from them first.

Checked in review and by the concurrency checklist. No cop can tell whether a write needs a lock.

## Undo the mark when a job can't be queued

A record marked as "being worked on" before its job is queued must be unmarked if queuing fails, or the page shows a spinner with nothing behind it. Solid Queue raises its own error, so `perform_later` does not return `false`: rescue, undo, then raise again.

```ruby
def queue_retry
  RetryPictureJob.perform_later(id, retry_token)
rescue StandardError
  self.class.where(id: id, retry_token: retry_token).update_all(NO_RETRY)
  raise
end
```

Every button that starts a job has a request spec where `perform_later` raises and the next click works.
