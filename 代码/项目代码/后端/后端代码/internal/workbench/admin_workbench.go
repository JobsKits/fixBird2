// Created by Jobs.
package workbench

import (
	"net/http"
	"time"
)

// 工作台只投影管理员可见工单的进度和未办事项，不返回原件、签名和审计历史。
type projectOverview struct {
	ID                string        `json:"id"`
	Version           int           `json:"version"`
	PlannedCompletion string        `json:"plannedCompletion"`
	Number            string        `json:"number"`
	Project           string        `json:"project"`
	Device            string        `json:"device"`
	Owner             string        `json:"owner"`
	CreatedAt         string        `json:"createdAt"`
	Status            string        `json:"status"`
	Tasks             []projectTask `json:"tasks"`
}
type projectTask struct {
	Title   string `json:"title"`
	Owner   string `json:"owner"`
	DueAt   string `json:"dueAt,omitempty"`
	VisitAt string `json:"visitAt,omitempty"`
}

func summarizeProject(order Order, names map[string]string) projectOverview {
	name := func(id string) string {
		if names[id] != "" {
			return names[id]
		}
		return id
	}
	owner := name(order.OwnerID)
	if owner == "" {
		owner = name(order.AssigneeID)
	}
	project := projectOverview{
		ID: order.ID, Number: order.Number, Project: order.Project, Device: order.Device,
		Version: order.Version, PlannedCompletion: order.PlannedCompletion,
		Owner: owner, CreatedAt: order.CreatedAt, Status: order.Status, Tasks: []projectTask{},
	}
	if order.Status == "completed" {
		return project
	}
	project.Tasks = append(project.Tasks, projectTask{Title: order.Summary.NextTask, Owner: owner})
	for _, visit := range order.Visits {
		if visit.StartedAt == "" {
			project.Tasks = append(project.Tasks, projectTask{Title: "上门行程", Owner: name(order.AssigneeID), VisitAt: visit.PlannedAt})
		}
	}
	for _, tasks := range [][]Task{order.Issues, order.Obligations} {
		for _, task := range tasks {
			if !task.Resolved {
				project.Tasks = append(project.Tasks, projectTask{Title: task.Title, Owner: name(task.OwnerID), DueAt: task.DueAt})
			}
		}
	}
	return project
}

func (s *Service) planCompletion(w http.ResponseWriter, r *http.Request, actor Actor) {
	if actor.Role != "admin" {
		writeFailure(w, fail(403, "forbidden", "仅管理员可调整整单计划"))
		return
	}
	s.write(w, r, actor, http.StatusOK, func(state *State, raw []byte) (any, error) {
		var input struct {
			Version int     `json:"version"`
			Date    *string `json:"date"`
		}
		if err := decodeStrict(raw, &input); err != nil {
			return nil, err
		}
		order, err := findOrder(state, r.PathValue("id"), actor)
		if err != nil {
			return nil, err
		}
		if err = versionCheck(order.Version, input.Version); err != nil {
			return nil, err
		}
		if order.Status == "completed" {
			return nil, fail(422, "completed", "已完结项目不能调整计划")
		}
		if input.Date == nil {
			return nil, fail(422, "date_required", "请指定计划日期或传空字符串清除")
		}
		if *input.Date != "" {
			date, err := time.Parse(time.DateOnly, *input.Date)
			if err != nil || date.Year() < 1 {
				return nil, fail(422, "invalid_date", "计划完成日期无效")
			}
		}
		if order.PlannedCompletion != *input.Date {
			now := s.now()
			addEvent(order, actor, "plan_completion", "调整计划完成日期", order.PlannedCompletion+" → "+*input.Date, true, now)
			order.PlannedCompletion = *input.Date
			order.Version++
			order.UpdatedAt = nowString(now)
		}
		return map[string]any{"id": order.ID, "date": order.PlannedCompletion, "version": order.Version}, nil
	})
}
