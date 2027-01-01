// Created by Jobs.
package workbench

import (
	"cmp"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"time"
)

var supportVersion = regexp.MustCompile(`^[0-9]{1,4}(\.[0-9]{1,4}){1,3}$`)

func (q *supportSearch) prepare(f *supportFilter) bool {
	q.Query, q.User = strings.TrimSpace(q.Query), strings.TrimSpace(q.User)
	switch q.Scene {
	case "", "login", "account", "rate", "server", "report":
	default:
		return false
	}
	if q.Client != "" && q.Client != "Web" && q.Client != "Flutter" || q.Version != "" && !supportVersion.MatchString(q.Version) {
		return false
	}
	switch value := strings.ToLower(q.Query); {
	case supportLogService(value):
		q.Query = "service:" + value
	case value == "4xx" || value == "5xx":
		q.Query = "level:warn"
		if value == "5xx" {
			q.Query = "level:error"
		}
	case strings.HasPrefix(value, "http ") && len(value) == 8:
		q.Query = value[5:]
	}
	if !f.parse(q.Query) || q.Service != "" && (!supportLogService(q.Service) || f.service != "" && q.Service != f.service) ||
		q.Level != "" && (q.Level != "warn" && q.Level != "error" || f.level != "" && q.Level != f.level) ||
		q.Status != 0 && (q.Status < 400 || q.Status > 599 || f.status != 0 && q.Status != f.status) {
		return false
	}
	if q.Level != "" {
		f.level = q.Level
	}
	if q.Status != 0 {
		f.status = q.Status
	}
	if q.Service != "" {
		f.service = q.Service
	}
	for _, field := range []struct {
		key  string
		used bool
	}{
		{"service", q.Service != ""}, {"status", q.Status != 0}, {"level", q.Level != ""}, {"scene", q.Scene != ""}, {"user", q.User != ""}, {"client", q.Client != ""}, {"version", q.Version != ""},
	} {
		if field.used && !slices.Contains(f.fields, field.key) {
			f.fields = append(f.fields, field.key)
		}
	}
	return true
}

func (q supportSearch) includes(e supportItem, f supportFilter) bool {
	if f.users != nil && !f.users[e.actorID] || q.Client != "" && (e.Client == nil || e.Client.Platform != q.Client) ||
		q.Version != "" && (e.Client == nil || e.Client.Version != q.Version) {
		return false
	}
	switch q.Scene {
	case "login":
		return e.Action == "login"
	case "account":
		return e.Status == 401 || e.Status == 403
	case "rate":
		return e.Status == 429
	case "server":
		return e.Status >= 500
	case "report":
		return e.Client != nil
	}
	return true
}

type supportGroup struct {
	Service string    `json:"service"`
	Code    string    `json:"code,omitempty"`
	Status  int       `json:"status,omitempty"`
	Count   int       `json:"count"`
	Latest  time.Time `json:"latest"`
}
type supportSummary struct {
	Previous *int            `json:"previous"`
	Users    int             `json:"users"`
	Errors   int             `json:"errors"`
	Groups   []supportGroup  `json:"groups"`
	Rank     []supportGroup  `json:"rank"`
	Monitor  []serviceHealth `json:"monitor"`
}
type supportStats struct {
	previous, errors int
	users            map[string]bool
	groups, rank     map[string]supportGroup
}

func newSupportStats() supportStats {
	return supportStats{users: map[string]bool{}, groups: map[string]supportGroup{}, rank: map[string]supportGroup{}}
}
func (s *supportStats) add(e supportItem) {
	if e.actorID != "" {
		s.users[e.actorID] = true
	}
	if e.Status >= 500 {
		s.errors++
	}
	key := e.Service + "/" + e.Code + "/" + strconv.Itoa(e.Status)
	group, rank := s.groups[key], s.rank[e.Service]
	group.Service, group.Code, group.Status = e.Service, e.Code, e.Status
	rank.Service = e.Service
	group.Count++
	rank.Count++
	if e.At.After(group.Latest) {
		group.Latest = e.At
	}
	if e.At.After(rank.Latest) {
		rank.Latest = e.At
	}
	s.groups[key], s.rank[e.Service] = group, rank
}
func (s *supportStats) finish(comparable bool) supportSummary {
	ordered := func(counts map[string]supportGroup) []supportGroup {
		rows := make([]supportGroup, 0, len(counts))
		for _, row := range counts {
			rows = append(rows, row)
		}
		slices.SortFunc(rows, func(a, b supportGroup) int {
			return cmp.Or(cmp.Compare(b.Count, a.Count), b.Latest.Compare(a.Latest), cmp.Compare(a.Service, b.Service), cmp.Compare(a.Code, b.Code), cmp.Compare(a.Status, b.Status))
		})
		return rows[:min(len(rows), 20)]
	}
	result := supportSummary{Users: len(s.users), Errors: s.errors, Rank: ordered(s.rank), Groups: ordered(s.groups)}
	if comparable {
		result.Previous = &s.previous
	}
	return result
}
