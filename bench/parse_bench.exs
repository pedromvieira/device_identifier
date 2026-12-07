# Usage: mix run bench/parse_bench.exs

unless DeviceIdentifier.ready?() do
  raise "Database is not loaded. Run `mix device_identifier.sync` first."
end

samples = %{
  "Desktop Chrome (Windows 10)" =>
    {"Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36",
     []},
  "Desktop Safari (macOS)" =>
    {"Mozilla/5.0 (Macintosh; Intel Mac OS X 14_4_1) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4.1 Safari/605.1.15",
     []},
  "Android Smartphone (Samsung Galaxy)" =>
    {"Mozilla/5.0 (Linux; Android 14; SM-S918B) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.6367.82 Mobile Safari/537.36",
     []},
  "iPhone Safari (iOS)" =>
    {"Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Mobile/15E148 Safari/604.1",
     []},
  "Googlebot" =>
    {"Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)", []},
  "HbbTV Smart TV" =>
    {"Opera/9.80 (Linux mips; HbbTV/1.2.1 (; Philips; ; ; ; )) CE-HTML/1.0 NETTV/4.2.0", []},
  "Client Hints (Windows 11 + Edge)" =>
    {"Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36 Edg/124.0.0.0",
     [
       {"sec-ch-ua",
        "\"Chromium\";v=\"124\", \"Microsoft Edge\";v=\"124\", \"Not-A.Brand\";v=\"99\""},
       {"sec-ch-ua-mobile", "?0"},
       {"sec-ch-ua-platform", "\"Windows\""},
       {"sec-ch-ua-platform-version", "\"15.0.0\""},
       {"sec-ch-ua-arch", "\"x86\""},
       {"sec-ch-ua-bitness", "\"64\""}
     ]}
}

Benchee.run(
  %{
    "DeviceIdentifier.parse" => fn {ua, headers} ->
      DeviceIdentifier.parse(ua, headers)
    end
  },
  inputs: samples,
  warmup: 0.5,
  time: 1.5,
  memory_time: 0.5
)
