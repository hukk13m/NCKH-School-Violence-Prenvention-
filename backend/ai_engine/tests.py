"""Test từ điển từ khóa, luật nâng mức và cảnh báo tức thì.  Chạy:  python manage.py test ai_engine"""
from unittest import mock

from django.test import TestCase
from rest_framework.authtoken.models import Token
from rest_framework.test import APIClient

from cases.models import Case
from communications.models import Notification
from users.models import Class, Role, User

from .keywords import detect, normalize


def make_user(username, role_name, **kw):
    role, _ = Role.objects.get_or_create(role_name=role_name)
    return User.objects.create_user(username=username, email=f"{username}@test.local",
                                    password="Mk-test-2026!", role=role, **kw)


class KeywordTests(TestCase):
    def test_normalize_teencode_quotes_repeats(self):
        self.assertEqual(normalize("M coi chừng đấyyyy, nó sẽ 'xử' em"), "mày coi chừng đấy , nó sẽ xử em")

    def test_unaccented_text_matches(self):
        r = detect("no cam dao doa em o cong truong")
        self.assertIn("kw_vu_khi", r.rules)

    def test_rules(self):
        cases = {
            "Em không muốn sống nữa": ("kw_tu_hai", "critical"),
            "Em đang bị đánh ở nhà vệ sinh, cứu em": ("kw_khan_cap", "critical"),
            "Bạn ấy cầm dao rọc giấy dí vào em": ("kw_vu_khi", "high"),
            "Có điện thoại quay lén trong nhà vệ sinh nữ": ("kw_xam_hai", "high"),
            "Nó bảo tan học ra cổng sau, coi chừng": ("kw_cu_the", "high"),
        }
        for text, (rule, level) in cases.items():
            r = detect(text)
            self.assertIn(rule, r.rules, text)
            self.assertEqual(r.min_level, level, text)

    def test_sos_is_at_least_high(self):
        self.assertEqual(detect("giúp với", "sos").min_level, "high")

    def test_no_false_alarm_on_normal_reports(self):
        for text in ["Đèn hành lang tầng 4 tòa C bị hỏng, mong sửa sớm",
                     "Em làm rơi thẻ sinh viên ở khu nhà xe",
                     "Hai bạn tranh luận về bài thuyết trình nhưng đã thống nhất được",
                     "Có người quay lén lúc em vấp ngã rồi đăng TikTok"]:  # chế giễu, không phải xâm hại tình dục
            r = detect(text)
            self.assertIsNone(r.min_level, text)

    def test_violence_at_a_place_is_not_a_specific_threat(self):
        self.assertNotIn("kw_cu_the", detect("Bạn ấy xô ngã em lúc tan học").rules)

    def test_k_score_combines_categories(self):
        self.assertEqual(detect("Không có gì").score, 0.0)
        one = detect("nó chửi em").score
        two = detect("nó chửi em và tẩy chay em").score
        self.assertGreater(two, one)


class InstantAlertTests(TestCase):
    def setUp(self):
        self.lop = Class.objects.create(class_name="K24-C")
        self.student = make_user("sv", "Student", assigned_class=self.lop)
        self.homeroom = make_user("gvcn", "Teacher", assigned_class=self.lop)
        self.other_teacher = make_user("gv_khac", "Teacher")
        self.ctsv = make_user("ctsv", "Student Affairs")
        self.counselor = make_user("tuvan", "Counselor")
        self.c = APIClient()
        self.c.credentials(HTTP_AUTHORIZATION=f"Token {Token.objects.create(user=self.student).key}")

    def send(self, **data):
        with mock.patch("cases.views.enqueue_analysis"):
            r = self.c.post("/api/cases/create/", data, format="json")
        self.assertEqual(r.status_code, 201, r.content)
        return Case.objects.get(id=r.json()["case"]["id"])

    def recipients(self, case):
        return set(Notification.objects.filter(case=case).values_list("user__username", flat=True))

    def test_weapon_alerts_high_level_recipients_and_raises_priority(self):
        case = self.send(description="Bạn ấy cầm dao dí vào em trong lớp")
        self.assertEqual(case.priority, "high")
        self.assertEqual(self.recipients(case), {"gvcn", "ctsv"})  # không báo giáo viên lớp khác, không báo người gửi
        n = Notification.objects.filter(case=case).first()
        self.assertNotIn("cầm dao", n.content)  # không lộ nội dung phản ánh
        self.assertIn("vũ khí", n.content)

    def test_self_harm_alerts_counselor(self):
        case = self.send(description="Em mệt mỏi lắm, không muốn sống nữa")
        self.assertEqual(case.priority, "critical")
        self.assertIn("tuvan", self.recipients(case))

    def test_normal_report_no_alert(self):
        case = self.send(description="Wifi khu tự học hay bị mất kết nối")
        self.assertEqual(case.priority, "medium")
        self.assertFalse(Notification.objects.exists())

    def test_notification_api_only_shows_own_and_marks_read(self):
        case = self.send(description="Bạn ấy cầm dao dí vào em")
        teacher = APIClient()
        teacher.credentials(HTTP_AUTHORIZATION=f"Token {Token.objects.create(user=self.homeroom).key}")
        data = teacher.get("/api/notifications/").json()
        self.assertEqual(data["unread"], 1)
        self.assertEqual(data["notifications"][0]["case_id"], case.id)
        self.assertEqual(self.c.get("/api/notifications/").json()["unread"], 0)  # người gửi không nhận
        self.assertEqual(teacher.post("/api/notifications/read/", {}, format="json").json()["updated"], 1)
        self.assertEqual(teacher.get("/api/notifications/").json()["unread"], 0)


class AnalyzeWithKeywordsTests(TestCase):
    def test_keyword_k_and_floor_sent_to_ai_and_fallback_respects_floor(self):
        from .tasks import analyze_case
        case = Case.objects.create(description="Em đang bị đánh, cứu em", report_type="report")
        with mock.patch("ai_engine.service.requests.post", side_effect=OSError("AI tắt")) as post:
            result = analyze_case(case.id)
        sent = post.call_args.kwargs["json"]
        self.assertEqual(sent["min_level"], "critical")
        self.assertIn("kw_khan_cap", sent["min_level_reasons"])
        self.assertGreater(sent["keyword_score"], 0.8)
        # AI không phản hồi: kết quả dự phòng vẫn giữ mức tối thiểu và K từ khóa
        self.assertEqual(result.risk_level, "critical")
        self.assertEqual(result.keyword_score, sent["keyword_score"])
        self.assertEqual(result.keyword_version, "kw-v1")
        from .explain import components, escalation_names
        k = next(c for c in components(result) if c.key == "K")
        self.assertIn("đang bị đánh", k.explanation)
        self.assertIn("Từ khóa sự việc đang xảy ra (đang bị đánh, cứu em...)", escalation_names(result.escalated_by))
