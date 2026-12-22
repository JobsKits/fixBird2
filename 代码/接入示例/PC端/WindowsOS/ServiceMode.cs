using System;
using System.Net.Http;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

public static class ServiceMode
{
    public static async Task<string> ReadAsync(HttpClient client, Uri origin, CancellationToken token = default)
    {
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(token);
        timeout.CancelAfter(TimeSpan.FromSeconds(5));
        using var response = await client.GetAsync(new Uri(origin, "/api/v38/healthz"), timeout.Token);
        response.EnsureSuccessStatusCode();
        using var json = JsonDocument.Parse(await response.Content.ReadAsByteArrayAsync(timeout.Token));
        var body = json.RootElement;
        var mode = body.GetProperty("mode").GetString();
        if (body.GetProperty("status").GetString() != "ok" ||
            body.GetProperty("version").GetString() != "3.8" ||
            mode is not ("production" or "synthetic_demo"))
            throw new JsonException("服务未就绪或版本不匹配");
        return mode;
    }
}
