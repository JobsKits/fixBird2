// Created by Jobs.
package workbench

import (
	"fmt"
	"net/http"
	"regexp"
	"slices"
	"strings"
	"unicode/utf8"
)

type supportView struct {
	ID       string   `json:"id"`
	Name     string   `json:"name"`
	Services []string `json:"services"`
}

var supportViewID = regexp.MustCompile("^[a-z][a-z0-9_-]{0,31}$")

func supportLogService(service string) bool {
	switch service {
	case "identity", "orders", "inventory", "purchases":
		return true
	}
	return false
}

// The workbench serves one internal company. A shared view ID cannot mean
// different permissions to different readers in that company.
func validateSupportViews(accounts []Account) error {
	registered := map[string]supportView{}
	for _, account := range accounts {
		if account.Actor.Role != "support" {
			if len(account.SupportViews) != 0 {
				return fmt.Errorf("业务账号不可配置客服授权")
			}
			continue
		}
		if account.Actor.CompanyID != "internal" || len(account.SupportViews) > 16 || account.Email != "" {
			return fmt.Errorf("客服账号归属、邮箱或视图数量无效")
		}
		seen := map[string]bool{}
		for _, view := range account.SupportViews {
			if !supportViewID.MatchString(view.ID) || seen[view.ID] || !textValid(view.Name, 1, 48) || strings.TrimSpace(view.Name) == "" || len(view.Services) == 0 {
				return fmt.Errorf("视图需要唯一标识、名称和可见服务")
			}
			seen[view.ID] = true
			for index, service := range view.Services {
				if !supportLogService(service) || slices.Contains(view.Services[:index], service) {
					return fmt.Errorf("视图服务无效或重复")
				}
			}
			if previous, exists := registered[view.ID]; exists && (view.Name != previous.Name || !slices.Equal(previous.Services, view.Services)) {
				return fmt.Errorf("同一公司相同视图标识须对应同名、同范围视图")
			}
			registered[view.ID] = view
		}
	}
	return nil
}

func supportRoute(pattern string) bool {
	switch pattern {
	case "GET /api/v38/session", "POST /api/v38/logout", "GET /api/v38/support/logs/access", "POST /api/v38/support/logs/query", "POST /api/v38/support/logs/ops":
		return true
	}
	return false
}

func (s *Service) registerSupportRoutes(protected func(string, func(http.ResponseWriter, *http.Request, Actor))) {
	protected("GET /api/v38/support/logs/access", s.supportAccess)
	protected("POST /api/v38/support/logs/query", s.supportQuery)
	protected("POST /api/v38/support/logs/ops", s.supportOps)
	protected("POST /api/v38/support/logs/client", s.clientObservation)
	protected("GET /api/v38/admin/support/readers", s.supportReaders)
	protected("POST /api/v38/admin/support/readers", s.saveSupportReader)
}

func canManageViews(actor Actor) bool {
	return actor.Role == "admin" && actor.CompanyID == "internal"
}

func (s *Service) supportViewsLocked(actor Actor) []supportView {
	views := []supportView{}
	seen := map[string]bool{}
	for _, account := range s.state.Accounts {
		if account.Actor.Role != "support" || !activeActor(account.Actor) || account.Actor.CompanyID != actor.CompanyID || (!canManageViews(actor) && account.Actor.ID != actor.ID) {
			continue
		}
		for _, view := range account.SupportViews {
			if !seen[view.ID] {
				views = append(views, view)
				seen[view.ID] = true
			}
		}
	}
	return views
}

func (s *Service) supportAccess(w http.ResponseWriter, _ *http.Request, actor Actor) {
	s.mu.Lock()
	defer s.mu.Unlock()
	current, err := s.currentActorLocked(actor)
	if err != nil {
		writeFailure(w, err)
		return
	}
	allowed := canManageViews(current) || current.Role == "support"
	result := "denied"
	if allowed {
		result = "success"
	}
	if err = s.auditLocked(current, "support_access", "support_logs", result); err != nil {
		writeFailure(w, err)
		return
	}
	writeJSON(w, 200, map[string]any{"allowed": allowed, "views": s.supportViewsLocked(current)})
}

type supportReader struct {
	Actor Actor         `json:"actor"`
	Views []supportView `json:"views"`
}

func (s *Service) supportReaders(w http.ResponseWriter, _ *http.Request, actor Actor) {
	s.mu.Lock()
	defer s.mu.Unlock()
	current, err := s.currentActorLocked(actor)
	if err != nil {
		writeFailure(w, err)
		return
	}
	if !canManageViews(current) {
		writeFailure(w, fail(403, "forbidden", "仅管理员可管理技术客服"))
		return
	}
	readers := []supportReader{}
	for _, account := range s.state.Accounts {
		if account.Actor.Role == "support" && account.Actor.CompanyID == current.CompanyID {
			readers = append(readers, supportReader{account.Actor, account.SupportViews})
		}
	}
	if err = s.auditLocked(current, "support_readers", "support_logs", "success"); err != nil {
		writeFailure(w, err)
		return
	}
	writeJSON(w, 200, readers)
}

type supportGrant struct {
	Username    string        `json:"username"`
	Password    string        `json:"password"`
	AuthVersion int           `json:"authVersion"`
	Views       []supportView `json:"views"`
}

func (s *Service) saveSupportReader(w http.ResponseWriter, r *http.Request, actor Actor) {
	if !canManageViews(actor) {
		writeFailure(w, fail(403, "forbidden", "仅管理员可管理技术客服"))
		return
	}
	r.Body = http.MaxBytesReader(w, r.Body, 16384)
	s.write(w, r, actor, 200, func(state *State, raw []byte) (any, error) {
		var input supportGrant
		if err := decodeStrict(raw, &input); err != nil {
			return nil, err
		}
		input.Username = strings.ToLower(strings.TrimSpace(input.Username))
		if !validAuthUsername(input.Username) || input.Views == nil {
			return nil, fail(422, "invalid_reader", "请填写登录名和授权视图清单")
		}
		var reader *Account
		for i, account := range state.Accounts {
			if !strings.EqualFold(account.Actor.Username, input.Username) {
				continue
			}
			if account.Actor.Role != "support" || account.Actor.CompanyID != actor.CompanyID || account.Actor.AuthVersion != input.AuthVersion {
				return nil, fail(409, "reader_conflict", "账号已被占用或授权已变更，请刷新")
			}
			reader = &state.Accounts[i]
			break
		}
		if reader == nil {
			if input.AuthVersion != 0 || input.Password == "" || len(input.Views) == 0 {
				return nil, fail(422, "invalid_reader", "开户需初始密码及至少一个视图")
			}
			state.Accounts = append(state.Accounts, Account{Actor: Actor{ID: randomID("support_"), Username: input.Username, Name: input.Username, Role: "support", CompanyID: actor.CompanyID, Status: "active"}})
			reader = &state.Accounts[len(state.Accounts)-1]
		}
		if input.Password != "" {
			if utf8.RuneCountInString(strings.TrimSpace(input.Password)) < 12 || len(input.Password) > 256 {
				return nil, fail(422, "invalid_password", "密码至少 12 字符，至多 256 字节")
			}
			if err := validatePasswordEmoji(input.Password, input.Password); err != nil {
				return nil, err
			}
			reader.Salt = randomID("")
			hash, err := passwordHash(input.Password, reader.Salt)
			if err != nil {
				return nil, err
			}
			reader.Hash = hash
		}
		for _, view := range input.Views {
			slices.Sort(view.Services)
		}
		reader.SupportViews = input.Views
		reader.Actor.AuthVersion++
		if err := validateSupportViews(state.Accounts); err != nil {
			return nil, fail(422, "invalid_view", err.Error())
		}
		index := s.appendAudit(state, actor, "support_grant", reader.Actor.ID, "success")
		state.Audit[index].AuthBefore = input.AuthVersion
		state.Audit[index].AuthAfter = reader.Actor.AuthVersion
		for _, v := range input.Views {
			state.Audit[index].ResourceIDs = append(state.Audit[index].ResourceIDs, v.ID)
		}
		return reader.Actor, nil
	})
}
