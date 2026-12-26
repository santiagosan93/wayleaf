require "tempfile"

module Pdf
  class ChildProcess
    DEADLINE_SECONDS = 20
    SCRIPT = "require ARGV.shift; Pdf::Extraction.run(*ARGV)".freeze

    def self.read(path)
      new(path).read
    end

    def initialize(path)
      @path = path.to_s
    end

    def read
      Tempfile.create("pdf-extraction") do |output|
        Tempfile.create("pdf-extraction-errors") do |errors|
          status = run(output.path, errors.path)
          parse(File.read(output.path), status, errors.path)
        end
      end
    end

    private

      def run(output, errors)
        pid = Process.spawn(environment, *command, out: output, err: errors)
        waiter = Process.detach(pid)
        raise Unreadable.because("too_complex") unless waiter.join(DEADLINE_SECONDS)

        waiter.value
      ensure
        stop(pid, waiter) if waiter&.alive?
      end

      def stop(pid, waiter)
        Process.kill(:KILL, pid)
        waiter.join
      rescue Errno::ESRCH
        nil
      end

      def environment
        { "RUBYLIB" => $LOAD_PATH.grep(String).join(File::PATH_SEPARATOR), "RUBYOPT" => nil }
      end

      def command
        [ RbConfig.ruby, "--disable-gems", "-e", SCRIPT, Rails.root.join("app/services/pdf/extraction.rb").to_s, @path, limits.to_json ]
      end

      def limits
        Extraction::LIMITS.merge(text_chars: Books::MAX_TEXT_CHARS)
      end

      def parse(written, status, errors)
        data = JSON.parse(written, max_nesting: false)
        return Document.parse(data) unless data["refused"]

        Rails.logger.error("[Pdf::Extraction] #{data["refused"]} #{data["detail"]}") if data["detail"]
        raise Unreadable.because(data["refused"])
      rescue JSON::ParserError
        Rails.logger.error("[Pdf::Extraction] no result, #{status.inspect}: #{File.read(errors, 2_000)}")
        raise Unreadable.because("damaged")
      end
  end
end
