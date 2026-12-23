class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  def answer_once(ask, done: :finished?)
    return self if public_send(done)

    key = Zlib.crc32("#{self.class.table_name}/#{id}")
    self.class.connection.execute("SELECT pg_advisory_lock(#{key})")
    return self if reload.public_send(done)

    answer = ask.call
    with_lock { yield answer unless public_send(done) }
    self
  ensure
    self.class.connection.execute("SELECT pg_advisory_unlock(#{key})") if key
  end
end
