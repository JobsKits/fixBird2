// Created by Jobs.
package workbench

import (
	"io"
	"maps"
	"net/http"
	"slices"
	"time"
)

// A client can add its elapsed time once to its own observed server failure.
// This endpoint cannot manufacture a failure, change its status or trigger an alert.
type supportObservation struct {
	Platform string `json:"platform"`
	Version  string `json:"version"`
	Elapsed  int    `json:"elapsedMs"`
}

func (s *Service) clientObservation(w http.ResponseWriter, r *http.Request, actor Actor) {
	raw, err := io.ReadAll(http.MaxBytesReader(w, r.Body, 512))
	var in struct {
		TraceID string `json:"traceId"`
		supportObservation
	}
	if err != nil || decodeStrict(raw, &in) != nil || !supportTraceID.MatchString(in.TraceID) || (in.Platform != "Web" && in.Platform != "Flutter") || !supportVersion.MatchString(in.Version) || in.Elapsed < 0 || in.Elapsed > 120000 {
		writeFailure(w, fail(400, "invalid_report", "客户端诊断字段无效"))
		return
	}
	l := &s.support
	l.mu.Lock()
	now := s.now()
	for n := l.seq; n > 0 && n > l.seq-supportLogCapacity; n-- {
		e := &l.items[(n-1)%supportLogCapacity]
		if e.At.Before(now.Add(-2 * time.Minute)) {
			continue
		}
		if e.TraceID == in.TraceID && e.actorID == actor.ID && e.Client == nil {
			e.Client = &in.supportObservation
			break
		}
	}
	l.mu.Unlock()
	w.WriteHeader(http.StatusNoContent)
}

type supportAlert struct {
	ID      string    `json:"id"`
	Service string    `json:"service"`
	At      time.Time `json:"at"`
	Count   int       `json:"count"`
	Ack     bool      `json:"ack"`
}
type supportCase struct {
	ID       string    `json:"id"`
	Service  string    `json:"service"`
	At       time.Time `json:"at"`
	Code     string    `json:"code"`
	Status   int       `json:"status"`
	Resolved bool      `json:"resolved"`
}

type serviceHealth struct {
	Service   string `json:"service"`
	Count     int    `json:"count"`
	Threshold int    `json:"threshold"`
	Limited   bool   `json:"limited"`
}

func (l *supportLogStore) monitor(services []string, now, oldest time.Time) []serviceHealth {
	start := now.Add(-5 * time.Minute)
	counts := map[string]int{}
	for n := l.seq; n > 0 && n > l.seq-supportLogCapacity; n-- {
		row := l.items[(n-1)%supportLogCapacity]
		if row.Status >= 500 && !row.At.Before(start) && !row.At.After(now) {
			counts[row.Service]++
		}
	}
	out := make([]serviceHealth, 0, len(services))
	for _, svc := range services {
		out = append(out, serviceHealth{svc, counts[svc], l.rules[svc], oldest.After(start)})
	}
	return out
}

// Called on the write path under the ring lock, independently of console refreshes.
func (l *supportLogStore) detect(row supportItem) {
	threshold := l.rules[row.Service]
	if row.Status < 500 || threshold == 0 {
		return
	}
	count := l.monitor([]string{row.Service}, row.At, l.earliest)[0].Count
	if count < threshold {
		return
	}
	for i := range l.alerts {
		a := &l.alerts[i]
		if a.Service == row.Service && a.At.After(row.At.Add(-5*time.Minute)) {
			a.Count = count
			return
		}
	}
	l.alerts = append([]supportAlert{{ID: randomID("alert_"), Service: row.Service, At: row.At, Count: count}}, l.alerts[:min(len(l.alerts), 99)]...)
}

type supportOperation struct {
	ViewID    string `json:"viewId"`
	Action    string `json:"action"`
	ID        string `json:"id"`
	TraceID   string `json:"traceId"`
	Service   string `json:"service"`
	Threshold *int   `json:"threshold"`
	Language  string `json:"language"`
}

func (s *Service) operationScope(actor Actor, viewID string) []string {
	for _, v := range s.supportViewsLocked(actor) {
		if v.ID == viewID {
			return v.Services
		}
	}
	return nil
}
func (s *Service) supportOps(w http.ResponseWriter, r *http.Request, actor Actor) {
	raw, readErr := io.ReadAll(http.MaxBytesReader(w, r.Body, 1024))
	var op supportOperation
	s.mu.Lock()
	defer s.mu.Unlock()
	current, err := s.currentActorLocked(actor)
	if err != nil {
		writeFailure(w, err)
		return
	}
	deny := func(status int) {
		err := s.auditLocked(current, "support_ops", "support_logs", "denied")
		if err == nil {
			err = fail(status, "operation_denied", "请检查诊断记录和授权范围")
		}
		writeFailure(w, err)
	}
	if !canManageViews(current) && current.Role != "support" {
		deny(403)
		return
	}
	if readErr != nil || decodeStrict(raw, &op) != nil || !slices.Contains([]string{"", "zh-CN", "zh-TW", "en", "ja", "ko", "bo", "de", "es", "fr", "ru"}, op.Language) {
		deny(400)
		return
	}
	scope := s.operationScope(current, op.ViewID)
	allowed := func(service string) bool { return slices.Contains(scope, service) }
	if len(scope) == 0 || !canManageViews(current) && op.Action != "list" && op.Action != "analyze" {
		deny(403)
		return
	}
	now := s.now().UTC()
	l := &s.support
	key := "ops/" + current.ID
	rate := l.rates[key]
	if !rate.Until.After(now) {
		rate = loginAttempt{Until: now.Add(time.Minute)}
	}
	rate.Count++
	l.rates[key] = rate
	if rate.Count > 30 {
		writeFailure(w, fail(429, "query_limit", "操作过于频繁"))
		return
	}
	l.mu.Lock()
	defer l.mu.Unlock()
	cases := slices.Clone(s.state.SupportCases)
	alerts := slices.Clone(l.alerts)
	rules := maps.Clone(s.state.SupportRules)
	if rules == nil {
		rules = map[string]int{}
	}
	cutoff := now.Add(-24 * time.Hour)
	switch op.Action {
	case "list":
	case "configure":
		if !allowed(op.Service) {
			deny(403)
			return
		}
		if op.Threshold == nil || *op.Threshold < 0 || *op.Threshold > supportLogCapacity {
			deny(400)
			return
		}
		rules[op.Service] = *op.Threshold
	case "ack":
		index := slices.IndexFunc(alerts, func(a supportAlert) bool { return a.ID == op.ID && allowed(a.Service) && !a.At.Before(cutoff) })
		if index < 0 {
			deny(404)
			return
		}
		alerts[index].Ack = true
	case "resolve":
		index := slices.IndexFunc(cases, func(c supportCase) bool { return c.ID == op.ID && allowed(c.Service) })
		if index < 0 {
			deny(404)
			return
		}
		cases[index].Resolved = true
	case "create", "analyze":
		var event supportItem
		for n := l.seq; n > 0 && n > l.seq-supportLogCapacity; n-- {
			row := l.items[(n-1)%supportLogCapacity]
			if row.TraceID == op.TraceID && allowed(row.Service) && !row.At.Before(cutoff) {
				event = row
				break
			}
		}
		if event.TraceID == "" {
			deny(404)
			return
		}
		if op.Action == "analyze" {
			if err = s.auditLocked(current, "support_analyze", op.ViewID, "success"); err != nil {
				writeFailure(w, err)
				return
			}
			// Never hold a business or ingestion lock across inference. Re-check access on return.
			l.mu.Unlock()
			s.mu.Unlock()
			text, source := supportAnalysis(r.Context(), event, op.Language)
			s.mu.Lock()
			l.mu.Lock()
			after, err := s.currentActorLocked(actor)
			if err != nil || !slices.Contains(s.operationScope(after, op.ViewID), event.Service) {
				deny(403)
				return
			}
			writeJSON(w, 200, map[string]string{"source": source, "text": text})
			return
		}
		if !slices.ContainsFunc(cases, func(c supportCase) bool {
			return !c.Resolved && c.Service == event.Service && c.Code == event.Code && c.Status == event.Status
		}) {
			if len(cases) >= 256 {
				i := len(cases) - 1
				for i >= 0 && !cases[i].Resolved {
					i--
				}
				if i < 0 {
					deny(409)
					return
				}
				cases = slices.Delete(cases, i, i+1)
			}
			cases = append([]supportCase{{ID: randomID("case_"), Service: event.Service, Code: event.Code, Status: event.Status, At: now}}, cases...)
		}
	default:
		deny(400)
		return
	}
	old := s.state
	s.state.SupportRules, s.state.SupportCases = rules, cases
	if err = s.auditLocked(current, "support_"+op.Action, op.ViewID, "success"); err != nil {
		s.state = old
		writeFailure(w, err)
		return
	}
	l.rules, l.alerts = rules, alerts
	tickets := []supportCase{}
	visible := []supportAlert{}
	for _, c := range cases {
		if allowed(c.Service) {
			tickets = append(tickets, c)
		}
	}
	for _, a := range alerts {
		if allowed(a.Service) && !a.At.Before(cutoff) {
			visible = append(visible, a)
		}
	}
	writeJSON(w, 200, map[string]any{"tickets": tickets, "alerts": visible, "monitor": l.monitor(scope, now, l.earliest)})
}
