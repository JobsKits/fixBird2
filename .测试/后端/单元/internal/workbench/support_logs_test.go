// Created by Jobs.
package workbench

import (
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func TestSupportDiscover(t *testing.T) {
	s, p := testService(t)
	h := s.Handler("")
	call := func(token, method, path, body, key string, status int) *httptest.ResponseRecorder {
		t.Helper()
		req := httptest.NewRequest(method, "/api/v38"+path, strings.NewReader(body))
		req.Header.Set("Authorization", "Bearer "+token)
		req.Header.Set("Idempotency-Key", key)
		req.Header.Set("X-Repair-Trace-ID", "sensitive-email")
		res := httptest.NewRecorder()
		h.ServeHTTP(res, req)
		if res.Code != status {
			t.Fatalf("%s %s returned %d, want %d: %s", method, path, res.Code, status, res.Body.String())
		}
		return res
	}
	const grant = `{"username":"helpdesk","password":"temporary-password","views":[{"id":"field","name":"工单","services":["orders"]}]}`
	const readers = "/admin/support/readers"
	const query = "/support/logs/query"
	const access = "/support/logs/access"
	const all = `{"viewId":"field","minutes":15,"query":"","before":0}`
	admin, _, _ := s.login("admin", "1234", "test")
	user, _, _ := s.login("dispatcher", "Demo-Repair-2026!", "test")
	call(user, "POST", readers, grant, "bad", 403)
	call(user, "POST", query, all, "", 403)
	if !strings.Contains(call(user, "GET", access, "", "", 200).Body.String(), `"allowed":false`) {
		t.Fatal("ordinary role received access")
	}
	call(admin, "POST", readers, strings.Replace(grant, "helpdesk", "dispatcher", 1), "replace", 409)
	call(admin, "POST", readers, strings.Replace(grant, "orders", "work-logs", 1), "private", 422)
	call(admin, "POST", readers, grant, "ok", 200)
	call(admin, "POST", readers, grant, "ok", 200)
	if strings.Contains(call(admin, "GET", readers, "", "", 200).Body.String(), "password") {
		t.Fatal("password returned")
	}
	reader, actor, err := s.login("helpdesk", "temporary-password", "test")
	if err != nil || actor.Role != "support" {
		t.Fatal("reader unavailable", err)
	}
	if !strings.Contains(call(reader, "GET", access, "", "", 200).Body.String(), `"id":"field"`) {
		t.Fatal("view not visible")
	}
	for _, path := range []string{"/bootstrap", "/accounts", "/audit", "/export", "/admin/jobsim", "/work-logs", "/customer-directory", "/reminders", readers} {
		call(reader, "GET", path, "", "", 403)
	}
	call(reader, "POST", "/orders", "{}", "", 403)
	call(reader, "POST", readers, grant, "unauthorized", 403)
	call(reader, "POST", query, strings.Replace(all, "field", "other", 1), "", 403)
	call(reader, "POST", query, strings.Replace(all, `""`, `"service:identity"`, 1), "", 403)
	call(reader, "POST", query, strings.Replace(all, `""`, `"body:sensitive-email"`, 1), "", 400)
	call(reader, "POST", query, strings.Replace(all, "15", "9999", 1), "", 400)
	call("", "POST", "/login", `{"username":"sensitive-email","password":"temporary-password"}`, "", 401)
	failure := call(admin, "GET", "/orders/sensitive-email?phone=private-123", "", "", 404)
	trace := failure.Header().Get("X-Repair-Trace-ID")
	if !supportTraceID.MatchString(trace) {
		t.Fatal("missing generated trace ID")
	}
	for _, filter := range []string{"404", "HTTP_404", trace, `SERVICE:\"orders\" AND status:404 level:warn code:HTTP_404 traceId:` + trace} {
		body := strings.Replace(all, `""`, `"`+filter+`"`, 1)
		data := call(reader, "POST", query, body, "", 200).Body.String()
		var result supportResult
		if json.Unmarshal([]byte(data), &result) != nil || result.Total != 1 || len(result.Items) != 1 || result.Items[0].TraceID != trace || strings.Contains(data, "sensitive-email") || strings.Contains(data, "private-123") {
			t.Fatal("unexpected projection", data)
		}
	}
	if strings.Contains(string(p.data), trace) || strings.Contains(string(p.data), "sensitive-email") || strings.Contains(string(p.data), "temporary-password") || !strings.Contains(string(p.data), "support_query") {
		t.Fatal("unsafe persisted audit")
	}
	p.fail = true
	if strings.Contains(call(reader, "POST", query, all, "", 500).Body.String(), trace) {
		t.Fatal("failed audit disclosed logs")
	}
	p.fail = false
	restored, err := New(p)
	if err != nil {
		t.Fatal(err)
	}
	if _, a, err := restored.login("helpdesk", "temporary-password", "test"); err != nil || len(restored.supportViewsLocked(a)) != 1 || restored.support.seq != 0 {
		t.Fatal("restart should preserve grants only")
	}
	for s.support.rates[actor.ID].Count < 30 {
		call(reader, "POST", query, all, "", 200)
	}
	call(reader, "POST", query, all, "", 429)
	call(admin, "POST", readers, `{"username":"helpdesk","authVersion":1,"views":[]}`, "revoke", 200)
	call(reader, "GET", access, "", "", 401)
	token, _, _ := s.login("helpdesk", "temporary-password", "test")
	if !strings.Contains(call(token, "GET", access, "", "", 200).Body.String(), `"views":[]`) {
		t.Fatal("stale view")
	}
}

func TestSupportWindowAndPagination(t *testing.T) {
	var store supportLogStore
	now := time.Now().UTC()
	store.start(now.Add(-time.Hour))
	for i := 0; i < supportLogCapacity+1; i++ {
		store.record(supportItem{At: now.Add(-time.Minute), Service: "orders", Status: 503})
	}
	q := supportSearch{ViewID: "field", Minutes: 15}
	if !q.window(now) {
		t.Fatal("valid time rejected")
	}
	result := store.search(q, []string{"orders"}, supportFilter{}, now)
	if len(result.Items) != 30 || result.NextBefore == 0 || !result.Limited || result.Total != supportLogCapacity || result.Buckets[11] != supportLogCapacity {
		t.Fatal("counts or retention")
	}
	q.Before = result.NextBefore
	if !q.window(now.Add(time.Minute)) || q.To != now {
		t.Fatal("pagination shifted time window")
	}
	next := store.search(q, []string{"orders"}, supportFilter{}, now)
	if next.Items[0].seq >= result.Items[29].seq {
		t.Fatal("page overlap")
	}
	for _, q := range []supportSearch{{Minutes: 0, From: now.Add(-25 * time.Hour), To: now}, {Minutes: 0, From: now, To: now.Add(time.Minute)}, {Minutes: 15, From: now.Add(-time.Hour), To: now}} {
		q.ViewID = "field"
		if q.window(now) {
			t.Fatal("invalid time accepted")
		}
	}
}

func TestSupportConsole(t *testing.T) {
	s, p := testService(t)
	h := s.Handler("")
	post := func(token, path, body string, status int) string {
		t.Helper()
		req := httptest.NewRequest("POST", "/api/v38/"+path, strings.NewReader(body))
		req.Header.Set("Authorization", "Bearer "+token)
		req.Header.Set("Idempotency-Key", randomID("test_"))
		res := httptest.NewRecorder()
		h.ServeHTTP(res, req)
		if res.Code != status {
			t.Fatalf("%s: got %d want %d %s", path, res.Code, status, res.Body.String())
		}
		return res.Body.String()
	}
	admin, _, _ := s.login("admin", "1234", "local")
	user, _, _ := s.login("dispatcher", "Demo-Repair-2026!", "local")
	post(admin, "admin/support/readers", `{"username":"support2","password":"temporary-password","views":[{"id":"field","name":"工单","services":["orders"]}]}`, 200)
	reader, _, _ := s.login("support2", "temporary-password", "local")
	const query = "support/logs/query"
	const ops = "support/logs/ops"
	const client = "support/logs/client"
	const config = `{"viewId":"field","action":"configure","service":"orders","threshold":2}`
	const list = `{"viewId":"field","action":"list"}`
	post(reader, ops, config, 403)
	post(admin, ops, strings.Replace(config, "orders", "purchases", 1), 403)
	post(user, ops, list, 403)
	post(admin, ops, config, 200)
	req := httptest.NewRequest("GET", "/api/v38/orders/missing", nil)
	req.Header.Set("Authorization", "Bearer "+user)
	res := httptest.NewRecorder()
	h.ServeHTTP(res, req)
	trace := res.Header().Get("X-Repair-Trace-ID")
	if !supportTraceID.MatchString(trace) {
		t.Fatal("missing trace")
	}
	report := `{"platform":"Web","version":"3.8","traceId":"` + trace + `","elapsedMs":12}`
	post(admin, client, report, 204)
	post(reader, client, report, 403)
	post(user, client, strings.Replace(report, "3.8", "text/secret", 1), 400)
	post(user, client, report, 204)
	post(user, client, strings.Replace(report, "12}", "99}", 1), 204)
	filtered := `{"viewId":"field","minutes":5,"service":"orders","status":404,"scene":"report","client":"Web","version":"3.8","user":"dispatcher"}`
	post(reader, query, filtered, 403)
	data := post(admin, query, filtered, 200)
	for _, want := range []string{`"userId":"dispatcher"`, `"users":1`, `"authorizedAt"`, `"elapsedMs":12`, `"total":1`} {
		if !strings.Contains(data, want) {
			t.Fatal("missing", want, data)
		}
	}
	limited := post(reader, query, strings.Replace(filtered, `,"user":"dispatcher"`, "", 1), 200)
	if strings.Contains(limited, "dispatcher") || strings.Contains(limited, "userId") {
		t.Fatal("identity leaked")
	}
	post(reader, query, strings.Replace(filtered, `,"user":"dispatcher"`, `,"unused":"test"`, 1), 400)
	op := `{"viewId":"field","action":"create","traceId":"` + trace + `"}`
	post(reader, ops, op, 403)
	post(admin, ops, strings.Replace(op, trace, "bad", 1), 404)
	p.fail = true
	post(admin, ops, op, 500)
	p.fail = false
	if len(s.state.SupportCases) > 0 {
		t.Fatal("failed audit mutated cases")
	}
	post(admin, ops, op, 200)
	post(admin, ops, op, 200)
	if len(s.state.SupportCases) != 1 {
		t.Fatal("duplicate case")
	}
	post(admin, ops, `{"action":"resolve","viewId":"field","id":"`+s.state.SupportCases[0].ID+`"}`, 200)
	if !s.state.SupportCases[0].Resolved {
		t.Fatal("resolve")
	}
	t.Setenv("REPAIR_SUPPORT_AI_URL", "https://external.invalid/v1/chat/completions")
	t.Setenv("REPAIR_SUPPORT_AI_MODEL", "test")
	if !strings.Contains(post(reader, ops, strings.Replace(op, "create", "analyze", 1), 200), `"source":"rules"`) {
		t.Fatal("model should be disabled")
	}
	now := s.now()
	s.support.earliest = now.Add(-2 * time.Hour)
	for i := 0; i < 35; i++ {
		s.support.record(supportItem{At: now.Add(-time.Minute), Service: "orders", Status: 503, Level: "error", Code: "HTTP_503", actorID: "dispatcher"})
	}
	s.support.record(supportItem{At: now.Add(-40 * time.Minute), Service: "orders", Status: 503, Level: "error", Code: "HTTP_503"})
	s.support.record(supportItem{At: now.Add(-time.Minute), Service: "inventory", Status: 503, Level: "error", Code: "HTTP_503"})
	result := post(reader, query, `{"viewId":"field","minutes":30,"scene":"server","query":"5xx"}`, 200)
	var page supportResult
	if json.Unmarshal([]byte(result), &page) != nil || page.Total != 35 || len(page.Items) != 30 || len(page.Groups) != 1 || page.Groups[0].Count != 35 || page.Users != 1 || page.Previous == nil || *page.Previous != 1 || len(page.Monitor) != 1 || page.Monitor[0].Count != 35 {
		t.Fatal(result)
	}
	if len(s.support.alerts) != 1 {
		t.Fatal("failed to coalesce alert")
	}
	ack := `{"action":"ack","viewId":"field","id":"` + s.support.alerts[0].ID + `"}`
	post(reader, ops, ack, 403)
	post(admin, ops, ack, 200)
	if !s.support.alerts[0].Ack {
		t.Fatal("ack")
	}
	restored, err := New(p)
	if err != nil || len(restored.state.SupportCases) != 1 || !restored.state.SupportCases[0].Resolved || restored.support.rules["orders"] != 2 || restored.support.seq != 0 || strings.Contains(string(p.data), trace) {
		t.Fatal("persistence boundary", err)
	}
}

func TestSupportExplicitAnalysis(t *testing.T) {
	event := supportItem{Service: "orders", Code: "HTTP_503", Status: 503, TraceID: "do-not-send", actorID: "private-actor"}
	t.Setenv("REPAIR_SUPPORT_AI_MODEL", "support")
	t.Setenv("REPAIR_SUPPORT_AI_KEY", "")
	for _, path := range []string{"https://example.invalid/v1/chat/completions", "http://localhost/v1/chat/completions", "http://127.0.0.1:9000/other", "http://127.0.0.1:9000/v1/chat/completions?test=true"} {
		t.Setenv("REPAIR_SUPPORT_AI_URL", path)
		if supportAIEnabled() {
			t.Fatal("invalid model config")
		}
	}
	for _, content := range []string{"Check service status.", "<script>bad</script>", "https://example.invalid/"} {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			body, err := io.ReadAll(r.Body)
			if err != nil || strings.Contains(string(body), event.actorID) || strings.Contains(string(body), event.TraceID) || !strings.Contains(string(body), "HTTP_503") {
				t.Error("unapproved prompt")
			}
			_ = json.NewEncoder(w).Encode(map[string]any{"choices": []any{map[string]any{"message": map[string]string{"content": content}}}})
		}))
		t.Setenv("REPAIR_SUPPORT_AI_URL", server.URL+"/v1/chat/completions")
		text, src := supportAnalysis(t.Context(), event, "en")
		server.Close()
		if (src == "ai" && text == content) != (content == "Check service status.") {
			t.Fatal("unexpected analysis source", src)
		}
	}
}
