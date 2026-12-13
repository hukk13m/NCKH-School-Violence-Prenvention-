"""Test bảo mật và phân quyền API vụ việc.  Chạy:  python manage.py test cases users"""
import shutil
import tempfile
from datetime import timedelta
from unittest import mock

from django.core.files.uploadedfile import SimpleUploadedFile
from django.core.cache import cache
from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework.authtoken.models import Token
from rest_framework.test import APIClient

from users.models import Class, Role, User
from users.views import LoginThrottle

from .models import Assignment, Case, Evidence


def make_user(username, role_name, **kw):
    role, _ = Role.objects.get_or_create(role_name=role_name)
    return User.objects.create_user(username=username, email=f"{username}@test.local",
                                    password="Mk-test-2026!", role=role, **kw)


@mock.patch("cases.views.enqueue_analysis")  # không gọi AI thật trong test
class CaseApiSecurityTests(TestCase):
    def setUp(self):
        self.lop = Class.objects.create(class_name="K24-A")
        self.student = make_user("sv1", "Student", assigned_class=self.lop)
        self.other_student = make_user("sv2", "Student")
        self.teacher = make_user("gv1", "Teacher", assigned_class=self.lop)
        self.other_teacher = make_user("gv2", "Teacher")
        self.admin = make_user("ad1", "Admin")
        self.case_sv1 = Case.objects.create(report_id=self.student, description="bị đánh")
        self.case_sv2 = Case.objects.create(report_id=self.other_student, description="bị dọa")
        self.case_anon = Case.objects.create(report_id=None, description="ẩn danh")
        Assignment.objects.create(case=self.case_anon, assignee=self.other_teacher)

    def client_for(self, user=None):
        c = APIClient()
        if user:
            c.credentials(HTTP_AUTHORIZATION=f"Token {Token.objects.create(user=user).key}")
        return c

    def ids(self, user, **params):
        r = self.client_for(user).get("/api/cases/list/", params)
        self.assertEqual(r.status_code, 200)
        return {c["id"] for c in r.json()["cases"]}

    # --- xem danh sách
    def test_list_requires_login_even_with_role_param(self, _):
        r = self.client_for().get("/api/cases/list/", {"role": "admin"})
        self.assertEqual(r.status_code, 401)

    def test_student_sees_only_own_cases_and_role_param_is_ignored(self, _):
        self.assertEqual(self.ids(self.student, role="admin", user_id=self.admin.id), {self.case_sv1.id})

    def test_teacher_sees_assigned_and_own_class(self, _):
        self.assertEqual(self.ids(self.teacher), {self.case_sv1.id})  # sinh viên lớp mình
        self.assertEqual(self.ids(self.other_teacher), {self.case_anon.id})  # vụ được phân công

    def test_admin_sees_all(self, _):
        self.assertEqual(self.ids(self.admin), {self.case_sv1.id, self.case_sv2.id, self.case_anon.id})

    def test_expired_token_rejected(self, _):
        token = Token.objects.create(user=self.admin)
        Token.objects.filter(pk=token.pk).update(created=timezone.now() - timedelta(days=30))
        c = APIClient()
        c.credentials(HTTP_AUTHORIZATION=f"Token {token.key}")
        self.assertEqual(c.get("/api/cases/list/").status_code, 401)

    def test_locked_account_rejected(self, _):
        self.student.status = "locked"
        self.student.save()
        self.assertEqual(self.client_for(self.student).get("/api/cases/list/").status_code, 401)

    # --- đổi trạng thái
    def test_status_update_requires_login(self, _):
        r = self.client_for().post(f"/api/cases/{self.case_sv1.id}/status/", {"status": "closed"}, format="json")
        self.assertEqual(r.status_code, 401)

    def test_student_cannot_update_status(self, _):
        r = self.client_for(self.student).post(f"/api/cases/{self.case_sv1.id}/status/",
                                               {"status": "closed"}, format="json")
        self.assertEqual(r.status_code, 403)

    def test_teacher_cannot_update_case_outside_scope(self, _):
        r = self.client_for(self.teacher).post(f"/api/cases/{self.case_sv2.id}/status/",
                                               {"status": "closed"}, format="json")
        self.assertEqual(r.status_code, 404)
        self.case_sv2.refresh_from_db()
        self.assertEqual(self.case_sv2.status, "new")

    def test_teacher_updates_case_in_scope(self, _):
        r = self.client_for(self.teacher).post(f"/api/cases/{self.case_sv1.id}/status/",
                                               {"status": "in_progress"}, format="json")
        self.assertEqual(r.status_code, 200)

    # --- tạo vụ
    def test_create_requires_login(self, enqueue):
        r = self.client_for().post("/api/cases/create/", {"description": "x"}, format="multipart")
        self.assertEqual(r.status_code, 401)
        enqueue.assert_not_called()

    def test_create_uses_token_user_not_user_id_field(self, enqueue):
        r = self.client_for(self.student).post("/api/cases/create/",
                                               {"description": "bị chặn đánh", "user_id": self.admin.id},
                                               format="multipart")
        self.assertEqual(r.status_code, 201)
        self.assertEqual(Case.objects.get(id=r.json()["case"]["id"]).report_id, self.student)
        enqueue.assert_called_once()

    def test_create_anonymous_has_no_reporter(self, _):
        r = self.client_for(self.student).post("/api/cases/create/",
                                               {"description": "bị chặn đánh", "anonymous": "true"},
                                               format="multipart")
        self.assertEqual(r.status_code, 201)
        self.assertIsNone(Case.objects.get(id=r.json()["case"]["id"]).report_id)
        self.assertTrue(r.json()["case"]["is_anonymous"])

    def test_create_rejects_disallowed_file_type(self, _):
        f = SimpleUploadedFile("hack.exe", b"MZ", content_type="application/octet-stream")
        r = self.client_for(self.student).post("/api/cases/create/", {"description": "x", "files": [f]},
                                               format="multipart")
        self.assertEqual(r.status_code, 400)

    # --- tệp minh chứng
    def test_evidence_download_checks_permission(self, _):
        media = tempfile.mkdtemp()
        try:
            with override_settings(MEDIA_ROOT=media):
                ev = Evidence.objects.create(case=self.case_sv2, file_name="a.txt",
                                             file_url=SimpleUploadedFile("a.txt", b"noi dung"))
                url = f"/api/evidences/{ev.id}/file/"
                self.assertEqual(self.client_for(self.student).get(url).status_code, 404)
                r = self.client_for(self.admin).get(url)
                self.assertEqual(r.status_code, 200)
                self.assertEqual(b"".join(r.streaming_content), b"noi dung")
        finally:
            shutil.rmtree(media, ignore_errors=True)


class AuthApiTests(TestCase):
    def setUp(self):
        cache.clear()  # bộ đếm giới hạn đăng nhập dùng cache
        self.c = APIClient()
        self.student = make_user("sv1", "Student")

    def test_login_returns_real_token_and_rotates(self):
        r1 = self.c.post("/api/users/login/", {"email": "sv1", "password": "Mk-test-2026!"}, format="json")
        self.assertEqual(r1.status_code, 200)
        t1 = r1.json()["accessToken"]
        self.assertTrue(Token.objects.filter(key=t1, user=self.student).exists())
        t2 = self.c.post("/api/users/login/", {"email": "sv1", "password": "Mk-test-2026!"},
                         format="json").json()["accessToken"]
        self.assertNotEqual(t1, t2)
        self.assertFalse(Token.objects.filter(key=t1).exists())

    def test_wrong_password(self):
        r = self.c.post("/api/users/login/", {"email": "sv1", "password": "sai"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertNotIn("accessToken", r.json())

    def test_logout_revokes_token(self):
        key = self.c.post("/api/users/login/", {"email": "sv1", "password": "Mk-test-2026!"},
                          format="json").json()["accessToken"]
        self.c.credentials(HTTP_AUTHORIZATION=f"Token {key}")
        self.assertEqual(self.c.post("/api/users/logout/").status_code, 200)
        self.assertEqual(self.c.get("/api/cases/list/").status_code, 401)

    def test_register_cannot_create_teacher(self):
        r = self.c.post("/api/users/register/", {"email": "gv@test.local", "password": "Mk-test-2026!",
                                                 "fullName": "GV", "role": "teacher"}, format="json")
        self.assertEqual(r.status_code, 403)

    def test_register_rejects_weak_password(self):
        for pw in ("", "123", "password"):
            r = self.c.post("/api/users/register/", {"email": "a@test.local", "password": pw,
                                                     "fullName": "A"}, format="json")
            self.assertEqual(r.status_code, 400, pw)

    def test_register_student_ok(self):
        r = self.c.post("/api/users/register/", {"email": "new@test.local", "password": "Mk-test-2026!",
                                                 "fullName": "Sinh Viên"}, format="json")
        self.assertEqual(r.status_code, 201)
        self.assertEqual(User.objects.get(email="new@test.local").app_role, User.STUDENT)

    def test_login_throttled(self):
        # DRF đọc tốc độ lúc import nên patch thẳng trên lớp throttle
        with mock.patch.object(LoginThrottle, "THROTTLE_RATES", {"login": "3/min"}):
            codes = [self.c.post("/api/users/login/", {"email": "sv1", "password": "sai"},
                                 format="json").status_code for _ in range(5)]
        self.assertEqual(codes[:3], [400, 400, 400])
        self.assertEqual(codes[3:], [429, 429])


class AdminAndSerializerTests(TestCase):
    """Trang admin hiển thị giải thích điểm; serializer trả đủ trường cho app."""

    def setUp(self):
        from ai_engine.models import AIResult
        self.admin_user = User.objects.create_superuser("root", "root@test.local", "Mk-test-2026!")
        self.case = Case.objects.create(description="bị dọa", priority="high")
        self.pending = Case.objects.create(description="đang chờ AI", priority="low")
        self.ai = AIResult.objects.create(
            case=self.case, risk_score=0.69, risk_level="critical", category="de_doa",
            toxicity_score=0.9, sentiment_score=0.75, keyword_score=0.9, frequency_score=0.2, history_score=0.0,
            model_version="svps-decision-v2/Qwen3-1.7B", engine="local", confidence=0.8,
            level_probabilities={"critical": 0.7, "high": 0.3}, escalated_by=["vu_khi"])
        self.c = APIClient()
        self.c.force_login(self.admin_user)

    def test_admin_pages_render_explanation(self):
        r = self.c.get(f"/admin/ai_engine/airesult/{self.ai.id}/change/")
        self.assertEqual(r.status_code, 200)
        html = r.content.decode()
        self.assertIn("Giải thích điểm nguy cơ", html)
        self.assertIn("gây hại", html)
        self.assertNotIn("PhoBERT", html)  # engine hiện tại không dùng PhoBERT
        for url in ["/admin/ai_engine/airesult/", f"/admin/cases/case/{self.case.id}/change/", "/admin/cases/case/"]:
            self.assertEqual(self.c.get(url).status_code, 200, url)

    def test_serializer_fields(self):
        from .serializers import CaseSerializer
        done = CaseSerializer(self.case).data
        self.assertEqual(done["ai_status"], "done")
        self.assertEqual(done["ai_level_confidence"], 0.7)
        self.assertEqual(done["risk_level"], "critical")
        pending = CaseSerializer(self.pending).data
        self.assertEqual(pending["ai_status"], "pending")
        self.assertEqual(pending["risk_level"], "low")
        self.assertEqual(set(done), set(pending))
        self.assertEqual(len(done), 41)  # + priority_confirmed(_by,_at), history, ai_keywords
        self.assertIn("F", done["ai_score_explanations"])


@mock.patch("cases.views.enqueue_analysis")
class PeopleAndContextTests(TestCase):
    """Nạn nhân / người bị phản ánh khi gửi báo cáo và cách tính F, H (ai_engine/context.py)."""

    def setUp(self):
        self.lop = Class.objects.create(class_name="K24-B")
        self.reporter = make_user("sv_bao", "Student", assigned_class=self.lop)
        self.victim = make_user("sv_nan_nhan", "Student", full_name="Nguyễn Văn Nạn", assigned_class=self.lop)
        self.bully = make_user("sv_bat_nat", "Student", full_name="Trần Văn Bắt")
        self.c = APIClient()
        self.c.credentials(HTTP_AUTHORIZATION=f"Token {Token.objects.create(user=self.reporter).key}")

    def make_case(self, days_ago=0, **kw):
        accused = kw.pop("accused", [])
        case = Case.objects.create(description="vụ việc", **kw)
        Case.objects.filter(pk=case.pk).update(created_at=timezone.now() - timedelta(days=days_ago))
        case.refresh_from_db()
        case.accused.set(accused)
        return case

    # --- API gửi báo cáo
    def test_create_with_victim_and_accused(self, _):
        r = self.c.post("/api/cases/create/", {"description": "bị bắt nạt", "victim_id": self.victim.id,
                                               "accused_ids": [self.bully.id], "accused_description": "nhóm lớp bên"},
                        format="multipart")
        self.assertEqual(r.status_code, 201, r.content)
        case = Case.objects.get(id=r.json()["case"]["id"])
        self.assertEqual(case.victim, self.victim)
        self.assertEqual(list(case.accused.all()), [self.bully])
        self.assertEqual(case.accused_description, "nhóm lớp bên")
        self.assertEqual(r.json()["case"]["victim"]["name"], "Nguyễn Văn Nạn")

    def test_create_rejects_unknown_or_bad_ids(self, _):
        for bad in [{"victim_id": 999999}, {"accused_ids": "abc"}, {"victim_id": f"{self.victim.id},{self.bully.id}"}]:
            r = self.c.post("/api/cases/create/", {"description": "x", **bad}, format="multipart")
            self.assertEqual(r.status_code, 400, bad)
        self.assertFalse(Case.objects.exists())

    def test_create_without_people_still_works(self, _):
        r = self.c.post("/api/cases/create/", {"description": "chỉ mô tả"}, format="json")
        self.assertEqual(r.status_code, 201)
        self.assertIsNone(r.json()["case"]["victim"])
        self.assertEqual(r.json()["case"]["accused"], [])

    # --- API tìm người
    def test_search_people_returns_minimal_fields(self, _):
        r = self.c.get("/api/users/search/", {"q": "Văn"})
        self.assertEqual(r.status_code, 200)
        names = {p["name"] for p in r.json()["results"]}
        self.assertEqual(names, {"Nguyễn Văn Nạn", "Trần Văn Bắt"})
        self.assertEqual(set(r.json()["results"][0]), {"id", "name", "class_name", "role"})  # không lộ email
        self.assertEqual(self.c.get("/api/users/search/", {"q": "V"}).json()["results"], [])  # quá ngắn
        self.assertEqual(APIClient().get("/api/users/search/", {"q": "Văn"}).status_code, 401)

    # --- F, H
    def test_context_counts_same_accused_in_window_and_before(self, _):
        from ai_engine.context import SUBJECT, case_context
        self.make_case(days_ago=2, accused=[self.bully])                 # trong 7 ngày -> F
        self.make_case(days_ago=30, accused=[self.bully])                # trước đó -> H
        self.make_case(days_ago=40, victim=self.victim)                  # cùng nạn nhân -> H
        self.make_case(days_ago=1, accused=[make_user("khac", "Student")])  # người khác: không tính
        case = self.make_case(accused=[self.bully], victim=self.victim)
        ctx = case_context(case)
        self.assertEqual((ctx.frequency_count, ctx.history_count, ctx.basis), (2, 2, SUBJECT))

    def test_context_matches_handwritten_name(self, _):
        from ai_engine.context import SUBJECT, case_context
        self.make_case(days_ago=3, accused_description="Tuấn lớp 11A")
        ctx = case_context(self.make_case(accused_description="tuấn LỚP 11a"))
        self.assertEqual((ctx.frequency_count, ctx.basis), (2, SUBJECT))

    def test_context_falls_back_to_class_then_location(self, _):
        from ai_engine.context import CLASS, LOCATION, NONE, case_context
        self.make_case(days_ago=1, report_id=self.victim)  # cùng lớp K24-B
        self.assertEqual(case_context(self.make_case(report_id=self.reporter)).basis, CLASS)
        self.assertEqual(case_context(self.make_case(report_id=self.reporter)).frequency_count, 3)
        self.make_case(days_ago=1, location="Nhà xe")
        ctx = case_context(self.make_case(location="nhà xe"))
        self.assertEqual((ctx.frequency_count, ctx.basis), (2, LOCATION))
        self.assertEqual(case_context(self.make_case()).basis, NONE)

    def test_analyze_case_passes_context_to_ai_and_saves_basis(self, _):
        from ai_engine.tasks import analyze_case
        self.make_case(days_ago=1, accused=[self.bully])
        case = self.make_case(accused=[self.bully], report_id=self.reporter)
        fake = {"risk_score": 0.4, "risk_level_code": "medium", "T": 0.5, "S": 0.5, "K": 0.9, "F": 0.4, "H": 0.0,
                "category": "de_doa", "model_version": "svps-decision-v2/test", "engine": "local"}
        with mock.patch("ai_engine.tasks.analyze_case_risk", return_value=fake) as call:
            result = analyze_case(case.id)
        self.assertEqual(call.call_args.kwargs["frequency_count"], 2)
        self.assertEqual(call.call_args.kwargs["history_count"], 0)
        self.assertEqual(result.context_basis, "subject")
        from ai_engine.explain import components
        f = next(c for c in components(result) if c.key == "F")
        self.assertIn("nạn nhân / người bị phản ánh", f.explanation)
