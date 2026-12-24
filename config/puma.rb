threads_count = ENV.fetch("RAILS_MAX_THREADS", 3)
threads threads_count, threads_count

port ENV.fetch("PORT", 3000)

plugin :tmp_restart

if ENV.fetch("SOLID_QUEUE_IN_PUMA", "false") == "true"
  plugin :solid_queue
  solid_queue_mode :async
end

pidfile ENV.fetch("PIDFILE") if ENV.key?("PIDFILE")
