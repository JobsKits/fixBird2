// Created by Jobs.
package workbench

import (
	"crypto/rand"
	"fmt"
	"io"
	"net/http"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"sync"
	"time"
)

const supportLogCapacity = 4096

type supportItem struct {
	seq        int64
	actorID    string
	Received   time.Time           `json:"receivedAt"`
	UserID     string              `json:"userId,omitempty"`
	Authorized *time.Time          `json:"authorizedAt,omitempty"`
	Client     *supportObservation `json:"client,omitempty"`
	Action     string              `json:"action,omitempty"`
	At         time.Time           `json:"at"`
	Service    string              `json:"service"`
	Level      string              `json:"level"`
	Status     int                 `json:"status"`
	Code       string              `json:"code"`
	TraceID    string              `json:"traceId"`
	DurationMs int64               `json:"durationMs"`
}

type supportLogStore struct {
	mu       sync.Mutex
	earliest time.Time
	seq      int64
	items    [supportLogCapacity]supportItem
	rates    map[string]loginAttempt
	rules    map[string]int
	alerts   []supportAlert
}

func (l *supportLogStore) start(at time.Time) {
	l.earliest = at.UTC()
	l.rates = map[string]loginAttempt{}
}

type diagnosticWriter struct {
	http.ResponseWriter
	request    *http.Request
	logs       *supportLogStore
	now        func() time.Time
	started    time.Time
	received   time.Time
	code       string
	actorID    string
	authorized time.Time
}

// Only fixed, reviewed business codes may accompany the HTTP status.
func (w *diagnosticWriter) classify(code string) {
	switch code {
	case "version_conflict", "idempotency_conflict", "forbidden", "invalid_credentials", "login_rate_limited", "unauthenticated", "invalid_json", "invalid_page", "expired_quote", "unknown_action":
		w.code = strings.ToUpper(code)
	}
}

func (w *diagnosticWriter) Unwrap() http.ResponseWriter { return w.ResponseWriter }

// Match registered route templates, never user URLs, uploaded files, work logs or payloads.
func diagnosticService(pattern string) string {
	switch pattern {
	case "POST /api/v38/login", "POST /api/v38/register", "POST /api/v38/reset-password":
		return "identity"
	case "GET /api/v38/orders", "POST /api/v38/orders", "GET /api/v38/orders/{id}", "POST /api/v38/orders/{id}/actions", "POST /api/v38/auto-accept", "POST /api/v38/admin/projects/{id}/plan":
		return "orders"
	case "GET /api/v38/parts/{id}", "POST /api/v38/loans", "POST /api/v38/loans/{id}/actions":
		return "inventory"
	case "GET /api/v38/purchases/{id}", "POST /api/v38/purchases", "POST /api/v38/purchases/{id}/receive":
		return "purchases"
	}
	return ""
}

func (w *diagnosticWriter) WriteHeader(status int) {
	service := diagnosticService(w.request.Pattern)
	if status >= 400 && status < 600 && service != "" {
		var b [16]byte
		rand.Read(b[:])
		b[6] = b[6]&15 | 64
		b[8] = b[8]&63 | 128
		trace := fmt.Sprintf("%x-%x-%x-%x-%x", b[:4], b[4:6], b[6:8], b[8:10], b[10:])
		level := "warn"
		if status >= 500 {
			level = "error"
		}
		if w.code == "" {
			w.code = "HTTP_" + strconv.Itoa(status)
		}
		item := supportItem{At: w.now().UTC(), Service: service, Level: level, Status: status, Code: w.code, TraceID: trace, DurationMs: time.Since(w.started).Milliseconds()}
		item.actorID = w.actorID
		item.Received = w.received
		if !w.authorized.IsZero() {
			item.Authorized = &w.authorized
		}
		if w.request.Pattern == "POST /api/v38/login" {
			item.Action = "login"
		}
		w.logs.record(item)
		w.Header().Set("X-Repair-Trace-ID", trace)
	}
	w.ResponseWriter.WriteHeader(status)
}

func (l *supportLogStore) record(item supportItem) {
	l.mu.Lock()
	defer l.mu.Unlock()
	slot := l.seq % supportLogCapacity
	if l.items[slot].At.After(l.earliest) {
		l.earliest = l.items[slot].At
	}
	l.seq++
	item.seq = l.seq
	l.items[slot] = item
	l.detect(item)
}

var supportTraceID = regexp.MustCompile("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")

type supportSearch struct {
	ViewID  string    `json:"viewId"`
	Minutes int       `json:"minutes"`
	From    time.Time `json:"from"`
	To      time.Time `json:"to"`
	Query   string    `json:"query"`
	Before  int64     `json:"before"`
	Scene   string    `json:"scene"`
	Service string    `json:"service"`
	Status  int       `json:"status"`
	Level   string    `json:"level"`
	User    string    `json:"user"`
	Client  string    `json:"client"`
	Version string    `json:"version"`
}

type supportFilter struct {
	service, level, code, traceID string
	status                        int
	fields                        []string
	admin                         bool
	users                         map[string]bool
}

var supportCode = regexp.MustCompile(`^[A-Z][A-Z0-9_]{0,63}$`)

// Parse a small, explicit grammar. Field names are fixed and values match exactly.
func (f *supportFilter) parse(input string) bool {
	if len(input) > 512 {
		return false
	}
	words := strings.Fields(input)
	and := false
	for i, word := range words {
		if strings.EqualFold(word, "AND") {
			if i == 0 || and || i == len(words)-1 {
				return false
			}
			and = true
			continue
		}
		and = false
		field, value, ok := strings.Cut(strings.ToLower(word), ":")
		if !ok {
			if len(words) != 1 {
				return false
			}
			value = field
			switch {
			case supportTraceID.MatchString(value):
				field = "traceid"
			case len(value) == 3 && value[0] >= '0' && value[0] <= '9':
				field = "status"
			default:
				field = "code"
			}
		}
		if len(value) > 1 && value[0] == '"' && value[len(value)-1] == '"' {
			value = value[1 : len(value)-1]
		}
		if value == "" || slices.Contains(f.fields, field) {
			return false
		}
		switch field {
		case "service":
			if !supportLogService(value) {
				return false
			}
			f.service = value
		case "level":
			if value != "error" && value != "warn" {
				return false
			}
			f.level = value
		case "traceid":
			if !supportTraceID.MatchString(value) {
				return false
			}
			f.traceID = value
		case "status":
			status, err := strconv.Atoi(value)
			if err != nil || len(value) != 3 || status < 400 || status > 599 {
				return false
			}
			f.status = status
		case "code":
			f.code = strings.ToUpper(value)
			if !supportCode.MatchString(f.code) {
				return false
			}
		default:
			return false
		}
		f.fields = append(f.fields, field)
	}
	return true
}

func (q *supportSearch) window(now time.Time) bool {
	if q.Before < 0 || q.Before > 1<<53-1 || !supportViewID.MatchString(q.ViewID) {
		return false
	}
	// Later pages keep the first page's end point, even if new errors arrive.
	switch q.Minutes {
	case 5, 15, 30, 60, 360, 1440:
		span := time.Duration(q.Minutes) * time.Minute
		if q.From.IsZero() && q.To.IsZero() {
			q.From, q.To = now.Add(-span), now
		} else if q.Before == 0 || q.To.Sub(q.From) > span {
			return false
		}
	case 0:
	default:
		return false
	}
	cutoff := now.Add(-24 * time.Hour)
	if q.Before > 0 && q.From.Before(cutoff) && !q.From.IsZero() {
		q.From = cutoff
	}
	return !q.From.Before(cutoff) && !q.To.After(now) && q.To.Sub(q.From) >= time.Millisecond
}

type supportResult struct {
	supportSummary
	From       time.Time     `json:"from"`
	To         time.Time     `json:"to"`
	OldestAt   time.Time     `json:"oldestAt"`
	Limited    bool          `json:"limited"`
	Items      []supportItem `json:"items"`
	Buckets    [12]int       `json:"buckets"`
	Total      int           `json:"total"`
	NextBefore int64         `json:"nextBefore"`
}

func (l *supportLogStore) search(q supportSearch, services []string, f supportFilter, now time.Time) supportResult {
	l.mu.Lock()
	defer l.mu.Unlock()
	oldest := l.earliest
	if cutoff := now.Add(-24 * time.Hour); oldest.Before(cutoff) {
		oldest = cutoff
	}
	result := supportResult{From: q.From, To: q.To, OldestAt: oldest, Limited: q.From.Before(oldest), Items: []supportItem{}}
	stats := newSupportStats()
	previous := q.From.Add(-q.To.Sub(q.From))
	for n := l.seq; n > 0 && n > l.seq-supportLogCapacity; n-- {
		event := l.items[(n-1)%supportLogCapacity]
		if event.At.Before(previous) || event.At.After(q.To) || !q.includes(event, f) || !slices.Contains(services, event.Service) ||
			f.service != "" && f.service != event.Service ||
			f.level != "" && f.level != event.Level ||
			f.code != "" && f.code != event.Code ||
			f.traceID != "" && f.traceID != event.TraceID ||
			f.status != 0 && f.status != event.Status {
			continue
		}
		if event.At.Before(q.From) {
			stats.previous++
			continue
		}
		stats.add(event)
		if f.admin {
			event.UserID = event.actorID
		}
		result.Total++
		bucket := min(11, int(event.At.Sub(q.From)*12/q.To.Sub(q.From)))
		result.Buckets[bucket]++
		if q.Before > 0 && event.seq >= q.Before {
			continue
		}
		if len(result.Items) < 30 {
			result.Items = append(result.Items, event)
		} else {
			result.NextBefore = result.Items[29].seq
		}
	}
	result.supportSummary = stats.finish(!previous.Before(oldest))
	result.Monitor = l.monitor(services, now, oldest)
	return result
}

func (s *Service) supportQuery(w http.ResponseWriter, r *http.Request, actor Actor) {
	raw, readErr := io.ReadAll(http.MaxBytesReader(w, r.Body, 4096))
	var q supportSearch
	var filter supportFilter
	s.mu.Lock()
	defer s.mu.Unlock()
	current, err := s.currentActorLocked(actor)
	if err != nil {
		writeFailure(w, err)
		return
	}
	viewID := "support_logs"
	deny := func(status int, code, message string) {
		err := s.auditLocked(current, "support_query", viewID, "denied")
		if err == nil {
			err = fail(status, code, message)
		}
		writeFailure(w, err)
	}
	now := s.now().UTC()
	rate := s.support.rates[current.ID]
	if !rate.Until.After(now) {
		rate = loginAttempt{Until: now.Add(time.Minute)}
	}
	rate.Count++
	s.support.rates[current.ID] = rate
	if rate.Count > 30 {
		if rate.Count == 31 {
			deny(429, "query_limit", "每分钟最多查询 30 次")
		} else {
			writeFailure(w, fail(429, "query_limit", "每分钟最多查询 30 次"))
		}
		return
	}
	if !canManageViews(current) && current.Role != "support" {
		deny(403, "forbidden", "没有日志查询权限")
		return
	}
	if readErr != nil || decodeStrict(raw, &q) != nil || !q.window(now) || !q.prepare(&filter) {
		deny(400, "invalid_search", "请检查查询条件和时间范围")
		return
	}
	filter.admin = canManageViews(current)
	if q.User != "" {
		if !filter.admin {
			deny(403, "forbidden", "用户检索仅供管理员使用")
			return
		}
		filter.users = map[string]bool{}
		for _, a := range s.state.Accounts {
			if a.Actor.ID == q.User || strings.EqualFold(a.Actor.Username, q.User) || a.Actor.Name == q.User {
				filter.users[a.Actor.ID] = true
			}
		}
	}
	if len(q.User) > 192 {
		deny(400, "invalid_search", "请检查查询条件和时间范围")
		return
	}
	for _, view := range s.supportViewsLocked(current) {
		if view.ID != q.ViewID {
			continue
		}
		viewID = view.ID
		if filter.service != "" && !slices.Contains(view.Services, filter.service) {
			break
		}
		result := s.support.search(q, view.Services, filter, now)
		// A failed audit must not release logs. Never persist raw filters or trace IDs.
		if err := s.auditLocked(current, "support_query", view.ID, "success", fmt.Sprintf("minutes=%d", q.Minutes), fmt.Sprintf("total=%d", result.Total), "fields="+strings.Join(filter.fields, ",")); err != nil {
			writeFailure(w, err)
			return
		}
		writeJSON(w, 200, result)
		return
	}
	deny(403, "view_required", "请检查数据视图和可见服务")
}
