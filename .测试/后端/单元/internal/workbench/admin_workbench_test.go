// Created by Jobs.
package workbench

import (
	"encoding/json"
	"encoding/pem"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestAdminWorkbenchScopeAndPagination(t *testing.T) {
	s, _ := testService(t)
	for i := 0; i < 35; i++ {
		s.state.Orders = append(s.state.Orders, s.state.Orders[0])
	}
	admin := testActor(s, "admin")
	if _, ok := s.dashboard(admin)["projects"]; ok {
		t.Fatal("legacy dashboard changed")
	}
	if _, ok := s.dashboardData(testActor(s, "customer"), true)["projects"]; ok {
		t.Fatal("private tasks exposed")
	}
	result := s.dashboardData(admin, true)
	projects := result["projects"].([]projectOverview)
	if len(projects) != len(s.state.Orders) || len(result["orders"].([]Order)) != 30 {
		t.Fatal("projection was paginated")
	}
	tasks := 0
	for _, project := range projects {
		tasks += len(project.Tasks)
	}
	if int64(tasks) != result["metrics"].(map[string]int64)["tasksCount"] {
		t.Fatal("todo list differs from metrics")
	}
	order := s.state.Orders[0]
	order.Obligations = []Task{{Title: "done", Resolved: true}, {Title: "open", DueAt: "2030-01-01T00:00:00Z"}}
	row := summarizeProject(order, nil)
	if len(row.Tasks) != 2 || row.Tasks[1].DueAt == "" {
		t.Fatal("deadline projection")
	}
	order.Status = "completed"
	if len(summarizeProject(order, nil).Tasks) != 0 {
		t.Fatal("closed project still has warnings")
	}
}

func TestAdminCompletionPlan(t *testing.T) {
	s, persistence := testService(t)
	h := s.Handler(t.TempDir())
	admin, _, err := s.login("admin", "1234", "test")
	if err != nil {
		t.Fatal(err)
	}
	client, _, err := s.login("customer", "Demo-Repair-2026!", "test")
	if err != nil {
		t.Fatal(err)
	}
	apply := func(who, key, body string, expected int) {
		t.Helper()
		req := httptest.NewRequest("POST", "/api/v38/admin/projects/wo_intake/plan", strings.NewReader(body))
		req.Header.Set("Authorization", "Bearer "+who)
		req.Header.Set("Idempotency-Key", key)
		res := httptest.NewRecorder()
		h.ServeHTTP(res, req)
		if res.Code != expected {
			t.Fatalf("status %d %s", res.Code, res.Body.String())
		}
	}
	setDate := `{"version":1,"date":"2030-12-25"}`
	apply(client, "nonadmin", setDate, 403)
	apply(admin, "invalid", `{"version":1,"date":"2030-02-30"}`, 422)
	apply(admin, "set", setDate, 200)
	apply(admin, "set", setDate, 200)
	apply(admin, "stale", setDate, 409)
	restored, err := New(persistence)
	if err != nil {
		t.Fatal(err)
	}
	order := testOrder(t, restored, "wo_intake")
	if order.Version != 2 || order.PlannedCompletion != "2030-12-25" || order.Status != "pending_intake" || order.Events[len(order.Events)-1].Type != "plan_completion" {
		t.Fatal("inconsistent plan state")
	}
	for _, name := range []string{"customer", "engineer", "dispatcher"} {
		view := s.view(order, &s.state, testActor(s, name))
		raw, _ := json.Marshal(view)
		if strings.Contains(string(raw), order.PlannedCompletion) {
			t.Fatalf("plan leaked to %s", name)
		}
	}
	apply(admin, "missing", `{"version":2}`, 422)
	apply(admin, "clear", `{"version":2,"date":""}`, 200)
	if testOrder(t, s, "wo_intake").PlannedCompletion != "" {
		t.Fatal("plan not cleared")
	}
	s.state.Orders[0].Status = "completed"
	apply(admin, "completed", `{"version":3,"date":"2030-12-26"}`, 422)
}

func TestAdminJobsIMAuthorization(t *testing.T) {
	s, _ := testService(t)
	t.Setenv("WB_JOBSIM_URL", "")
	t.Setenv("WB_JOBSIM_MONITOR_TOKEN_FILE", "")
	handler := s.Handler(t.TempDir())
	for _, c := range []struct {
		user, password string
		code           int
	}{{"", "", 401}, {"dispatcher", "Demo-Repair-2026!", 403}, {"admin", "1234", 200}} {
		req := httptest.NewRequest("GET", "/api/v38/admin/jobsim", nil)
		if c.user != "" {
			token, _, err := s.login(c.user, c.password, "test")
			if err != nil {
				t.Fatal(err)
			}
			req.Header.Set("Authorization", "Bearer "+token)
		}
		res := httptest.NewRecorder()
		handler.ServeHTTP(res, req)
		if res.Code != c.code || c.code == 200 && (!strings.Contains(res.Body.String(), "unconfigured") || res.Header().Get("Cache-Control") != "no-store") {
			t.Fatalf("user=%q status=%d", c.user, res.Code)
		}
	}
}

func TestJobsIMHTTPSProjection(t *testing.T) {
	dir := t.TempDir()
	token := strings.Repeat("a", 64)
	path := filepath.Join(dir, "monitor")
	ca := filepath.Join(dir, "ca.crt")
	if err := os.WriteFile(path, []byte(token+"\r\n"), 0600); err != nil {
		t.Fatal(err)
	}
	t.Setenv("WB_JOBSIM_MONITOR_TOKEN_FILE", path)
	t.Setenv("WB_JOBSIM_CA_FILE", ca)
	for _, scenario := range []struct{ mode, want string }{{"healthy", "healthy"}, {"overloaded", "overloaded"}, {"failed", "failed"}, {"stale", "stale"}, {"incomplete", "unavailable"}, {"redirect", "unavailable"}, {"bad", "denied"}} {
		t.Run(scenario.mode, func(t *testing.T) {
			server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				if r.URL.Path != "/api/host/monitor" || r.Header.Get("Authorization") != "Bearer "+token || r.Header.Get("Origin") != "" {
					t.Error("upstream contract")
					w.WriteHeader(400)
					return
				}
				status := "healthy"
				stamp := time.Now()
				roles := strings.Fields("gateway identity directory conversation message media control journal governance sync")
				switch scenario.mode {
				case "stale":
					stamp = stamp.Add(-time.Minute)
				case "incomplete":
					roles = roles[:9]
				case "redirect":
					http.Redirect(w, r, "/forbidden", 302)
					return
				case "bad":
					w.WriteHeader(401)
					return
				case "overloaded", "failed":
					status = scenario.mode
				}
				services := []monitorService{}
				ms := 21
				for _, role := range roles {
					services = append(services, monitorService{Role: role, Status: "healthy", Stage: "ok", LatencyMS: &ms})
				}
				if status != "healthy" {
					services[2].Status = status
					services[2].Stage = map[string]string{"failed": "database", "overloaded": "pool"}[status]
				}
				json.NewEncoder(w).Encode(map[string]any{"checkedAt": stamp, "status": status, "services": services, "ignored": token})
			}))
			defer server.Close()
			if err := os.WriteFile(ca, pem.EncodeToMemory(&pem.Block{Type: "CERTIFICATE", Bytes: server.Certificate().Raw}), 0600); err != nil {
				t.Fatal(err)
			}
			t.Setenv("WB_JOBSIM_URL", server.URL)
			got := readJobsIMMonitor(t.Context())
			data, _ := json.Marshal(got)
			if got.Status != scenario.want || strings.Contains(string(data), token) {
				t.Fatalf("status=%s", got.Status)
			}
		})
	}
	t.Setenv("WB_JOBSIM_URL", "http://localhost")
	if readJobsIMMonitor(t.Context()).Status != "configuration" {
		t.Fatal("accepted plain HTTP")
	}
}
