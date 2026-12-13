"""Test mức xử lý (phương án A), lịch sử duyệt, thống kê AI và thông báo.  python manage.py test cases"""
from unittest import mock

from django.test import TestCase
from rest_framework.authtoken.models import Token
from rest_framework.test import APIClient

from ai_engine.models import AIResult, ModelAudit
from communications import notify
from communications.models import Notification
from users.models import Class, Role, User

from .models import Assignment, Case, CaseHistory


def make_user(username, role_name, **kw):
    role, _ = Role.objects.get_or_create(role_name=role_name)
    return User.objects.create_user(username=username, email=f"{username}@test.local",
                                    password="Mk-test-2026!", role=role, **kw)


def client_for(user):
    c = APIClient()
    c.credentials(HTTP_AUTHORIZATION=f"Token {Token.objects.create(user=user).key}")
    return c


def ai(case, level, category="de_doa", score=0.5, needs_review=False):
    return AIResult.objects.create(case=case, risk_score=score, risk_level=level, category=category,
                                   model_version="svps-decision-test", needs_review=needs_review)


class ReviewTests(TestCase):
    def setUp(self):
        self.lop = Class.objects.create(class_name="K24-A")
        self.student = make_user("sv", "Student", assigned_class=self.lop)
        self.teacher = make_user("gv", "Teacher", assigned_class=self.lop)
        self.outsider = make_user("gv2", "Teacher")
        self.ctsv = make_user("ctsv", "Student Affairs")
        self.case = Case.objects.create(report_id=self.student, description="Bạn ấy dọa em", priority="medium")
        self.t = client_for(self.teacher)

    def review(self, client=None, case=None, **data):
        return (client or self.t).post(f"/api/cases/{(case or self.case).id}/review/", data, format="json")

    def test_confirm_saves_level_label_audit_and_history(self):
        ai(self.case, "high", "de_doa", 0.7)
        r = self.review(level="high", incident_type="bao_luc_the_chat", note="Đã gặp hai bên")
        self.assertEqual(r.status_code, 200, r.content)
        body = r.json()["case"]
        self.assertTrue(body["priority_confirmed"])
        self.assertEqual(body["priority_confirmed_by"], self.teacher.username)
        self.case.refresh_from_db()
        self.assertEqual((self.case.priority, self.case.incident_type), ("high", "bao_luc_the_chat"))
        a = ModelAudit.objects.get(case=self.case)
        self.assertEqual((a.ai_level, a.ai_label, a.previous_level, a.reviewed_level, a.reviewed_label),
                         ("high", "de_doa", "medium", "high", "bao_luc_the_chat"))
        self.assertEqual(a.ai_model_version, "svps-decision-test")
        self.assertTrue(CaseHistory.objects.filter(case=self.case, action="Xác nhận mức xử lý").exists())

    def test_lowering_below_ai_needs_reason(self):
        ai(self.case, "high")
        r = self.review(level="low")
        self.assertEqual(r.status_code, 400)
        self.assertIn("lý do", r.json()["error"])
        self.assertFalse(ModelAudit.objects.exists())
        self.assertEqual(self.review(level="low", note="Hai bạn đùa, đã xác minh").status_code, 200)

    def test_lowering_without_ai_compares_with_current_level(self):
        self.assertEqual(self.review(level="low").status_code, 400)  # AI chưa có: so với mức tạm (medium)
        self.assertEqual(self.review(level="high").status_code, 200)

    def test_invalid_input_and_permissions(self):
        self.assertEqual(self.review(level="rất cao").status_code, 400)
        self.assertEqual(self.review(level="high", incident_type="abc").status_code, 400)
        self.assertEqual(self.review(client=client_for(self.student), level="high").status_code, 403)
        self.assertEqual(self.review(client=client_for(self.outsider), level="high").status_code, 404)

    def test_ai_does_not_change_confirmed_level(self):
        from ai_engine.tasks import analyze_case
        self.review(level="medium")
        fake = {"risk_level_code": "critical", "risk_score": 0.9, "category": "bao_luc_the_chat",
                "model_version": "svps-decision-test"}
        with mock.patch("ai_engine.tasks.analyze_case_risk", return_value=fake):
            analyze_case(self.case.id)
        self.case.refresh_from_db()
        self.assertEqual(self.case.priority, "medium")
        self.assertEqual(self.case.ai_result.risk_level, "critical")  # AI vẫn ghi gợi ý
        self.assertFalse(Notification.objects.filter(type="alert_critical").exists())

    def test_ai_raises_unconfirmed_level_and_alerts(self):
        from ai_engine.tasks import analyze_case
        fake = {"risk_level_code": "high", "risk_score": 0.7, "category": "de_doa", "model_version": "svps-decision-test"}
        with mock.patch("ai_engine.tasks.analyze_case_risk", return_value=fake):
            analyze_case(self.case.id)
        self.case.refresh_from_db()
        self.assertEqual(self.case.priority, "high")
        users = set(Notification.objects.filter(type="alert_high").values_list("user__username", flat=True))
        self.assertEqual(users, {"gv", "ctsv"})
        # chấm lại cùng mức: không báo lần nữa
        with mock.patch("ai_engine.tasks.analyze_case_risk", return_value=fake):
            analyze_case(self.case.id)
        self.assertEqual(Notification.objects.filter(type="alert_high").count(), 2)

    def test_reviewer_raising_level_alerts_others(self):
        self.review(level="critical", note="")
        users = set(Notification.objects.filter(type="alert_critical").values_list("user__username", flat=True))
        self.assertIn("ctsv", users)
        self.assertNotIn("gv", users)  # không báo chính người vừa nâng
        self.assertNotIn("sv", users)  # không báo người báo

    def test_review_queue_order(self):
        urgent = Case.objects.create(report_id=self.student, description="a", priority="low")
        ai(urgent, "critical")
        unsure = Case.objects.create(report_id=self.student, description="b", priority="medium")
        ai(unsure, "medium", needs_review=True)
        done = Case.objects.create(report_id=self.student, description="c", status="resolved")
        self.review(case=Case.objects.create(report_id=self.student, description="d"), level="medium")
        ids = [c["id"] for c in self.t.get("/api/cases/review-queue/").json()["cases"]]
        self.assertEqual(ids[0], urgent.id)
        self.assertLess(ids.index(unsure.id), ids.index(self.case.id))
        self.assertNotIn(done.id, ids)
        self.assertEqual(len(ids), 3)

    def test_accuracy_uses_latest_review(self):
        ai(self.case, "medium", "de_doa")
        other = Case.objects.create(report_id=self.student, description="x", priority="low")
        ai(other, "low", "xuc_pham")
        self.review(level="medium", incident_type="de_doa")
        self.review(level="high", incident_type="de_doa")              # duyệt lại: lần mới nhất được tính
        self.review(case=other, level="low", incident_type="co_lap")
        d = self.t.get("/api/ai/accuracy/").json()
        self.assertEqual(d["reviewed_cases"], 2)
        self.assertEqual((d["level"]["agree"], d["ai_lower"], d["ai_higher"]), (1, 1, 0))
        self.assertEqual((d["label"]["agree"], d["label"]["total"]), (1, 2))
        self.assertEqual(d["by_label"]["co_lap"], {"total": 1, "agree": 0, "rate": 0.0})
        self.assertEqual(d["level_confusion"]["high"]["medium"], 1)


class NotificationSignalTests(TestCase):
    def setUp(self):
        self.student = make_user("sv", "Student")
        self.teacher = make_user("gv", "Teacher")
        self.admin = make_user("ad", "Admin")
        self.case = Case.objects.create(report_id=self.student, description="x")

    def test_assignment_notifies_assignee_not_assigner(self):
        Assignment.objects.create(case=self.case, assignee=self.teacher, assigned_by=self.admin)
        n = Notification.objects.get(type="assignment")
        self.assertEqual(n.user, self.teacher)
        Assignment.objects.create(case=self.case, assignee=self.admin, assigned_by=self.admin)
        self.assertEqual(Notification.objects.filter(type="assignment").count(), 1)

    def test_status_change_notifies_reporter_once(self):
        r = client_for(self.teacher)
        Assignment.objects.create(case=self.case, assignee=self.teacher)
        r.post(f"/api/cases/{self.case.id}/status/", {"status": "in_progress"}, format="json")
        r.post(f"/api/cases/{self.case.id}/status/", {"status": "in_progress"}, format="json")
        n = Notification.objects.filter(type="status")
        self.assertEqual([x.user for x in n], [self.student])
        self.assertIn("Đang thụ lý", n[0].content)
        self.assertNotIn("x", n[0].content.replace("xử", ""))  # không chứa lời phản ánh

    def test_anonymous_case_and_muted(self):
        anon = Case.objects.create(description="y")
        anon.status = "resolved"
        anon.save()
        with notify.muted():
            Assignment.objects.create(case=self.case, assignee=self.teacher)
        self.assertFalse(Notification.objects.exists())


class StatusNoteTests(TestCase):
    def test_note_saved_to_history_and_returned(self):
        student, teacher = make_user("sv", "Student"), make_user("gv", "Teacher")
        case = Case.objects.create(report_id=student, description="x")
        Assignment.objects.create(case=case, assignee=teacher)
        c = client_for(teacher)
        r = c.post(f"/api/cases/{case.id}/status/", {"status": "in_progress", "note": "Đã gặp hai bạn"}, format="json")
        self.assertEqual(r.status_code, 200)
        # API trả luôn hồ sơ mới (có lịch sử) để app không phải tải lại cả danh sách
        self.assertEqual(r.data["case"]["status"], "in_progress")
        self.assertEqual(r.data["case"]["history"][0]["action"], "Cập nhật xử lý")
        h = CaseHistory.objects.get(case=case)
        self.assertEqual(h.user, teacher)
        self.assertIn("Mới tiếp nhận → Đang thụ lý", h.description)
        self.assertIn("Đã gặp hai bạn", h.description)
        listed = c.get("/api/cases/list/").json()["cases"][0]
        self.assertEqual(listed["history"][0]["action"], "Cập nhật xử lý")
        # chỉ ghi chú, không đổi trạng thái: vẫn lưu; không ghi chú, không đổi: không lưu
        c.post(f"/api/cases/{case.id}/status/", {"status": "in_progress", "note": "Hẹn gặp phụ huynh"}, format="json")
        c.post(f"/api/cases/{case.id}/status/", {"status": "in_progress"}, format="json")
        self.assertEqual(CaseHistory.objects.filter(case=case).count(), 2)
