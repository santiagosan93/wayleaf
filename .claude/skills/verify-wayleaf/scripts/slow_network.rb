module SlowNetwork
  WRAPPER = <<~JS
    (() => {
      if (window.slowNetwork) return;
      const realFetch = window.fetch.bind(window);
      const net = window.slowNetwork = { match: null, hold: [], abort: "honor", status: null, sent: 0, gates: {}, log: [] };
      net.release = (n) => { if (net.gates[n]) net.gates[n](); };
      window.fetch = (input, options = {}) => {
        const url = String(input instanceof Request ? input.url : input);
        if (!net.match || !url.includes(net.match)) return realFetch(input, options);

        const n = net.sent++;
        const label = `#${n} ${options.method || "GET"} ${url.split("/").slice(-2).join("/")}`;
        const { signal, ...unsignalled } = options;
        const gate = net.hold.includes(n) ? new Promise((resolve) => { net.gates[n] = resolve; }) : Promise.resolve();
        net.log.push(`${label} ${net.hold.includes(n) ? "held" : "sent"}`);

        const send = gate.then(() => {
          if (signal?.aborted && net.abort === "honor") {
            net.log.push(`${label} aborted by the page before it was sent`);
            throw new DOMException("aborted", "AbortError");
          }
          if (net.status) {
            net.log.push(`${label} answered ${net.status} by the helper`);
            return new Response(null, { status: net.status });
          }
          return realFetch(input, net.abort === "late" ? unsignalled : options).then((response) => {
            net.log.push(`${label} answered ${response.status}${signal?.aborted ? " after the page aborted it" : ""}`);
            return response;
          });
        });
        if (net.abort !== "late" || !signal) return send;

        return Promise.race([send, new Promise((_, reject) => signal.addEventListener("abort", () => reject(new DOMException("aborted", "AbortError"))))]);
      };
    })();
  JS

  def self.install(page)
    page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source: WRAPPER)
    page.driver.browser.execute_cdp("Network.enable")
  end

  def self.set(page, match:, hold: [], abort: "honor", status: nil)
    page.execute_script(WRAPPER)
    page.execute_script("Object.assign(window.slowNetwork, arguments[0], { sent: 0, gates: {}, log: [] })", { "match" => match, "hold" => hold, "abort" => abort, "status" => status })
  end

  def self.release(page, request)
    page.execute_script("window.slowNetwork.release(#{request})")
  end

  def self.log(page)
    page.evaluate_script("window.slowNetwork ? window.slowNetwork.log : []")
  end

  def self.wait_for_log(page, pattern, seconds: 5)
    (seconds * 20).times do
      return true if log(page).any? { |line| line.match?(pattern) }

      sleep 0.05
    end
    false
  end

  def self.offline(page, offline)
    page.driver.browser.execute_cdp("Network.emulateNetworkConditions", offline: offline, latency: 0, downloadThroughput: -1, uploadThroughput: -1)
  end
end
