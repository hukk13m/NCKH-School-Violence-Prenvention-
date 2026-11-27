import json
from datetime import timedelta

from django.test import SimpleTestCase, TestCase, override_settings
from django.utils import timezone

from cases.models import Assignment, Case, CaseHistory
from communications.models import Notification
from users.models import Class, Role, User

from .models import AIResult, ModelAudit
from .services import keywords, risk
from .services.engine import AnalysisEngine, set_engine
from .services.pipeline import analyze_case, count_frequency_history
from .services.preprocess import normalize
from .services.scorers import SeverityPrediction


# ---------------------------------------------------------------- pure logic
class PreprocessTests(SimpleTestCase):
    def test_teencode_and_repeats(self):
        self.assertEqual(normalize("M ngooooo quá, ko ai chơi vs m"),
                         "mày ngo quá , không ai chơi với mày")

    def test_leet_but_keep_times(self):
        self.assertIn("danh", normalize("d4nh m lúc 15h"))
        self.assertIn("15h", normalize("d4nh m lúc 15h"))

    def test_pii_masked(self):
        out = normalize("gọi 0912 345 678 hoặc a.b@gmail.com xem https://fb.com/x")
        self.assertNotIn("0912", out)
        self.assertNotIn("gmail", out)
        self.assertIn("__phone__", out)
        self.assertIn("__email__", out)
        self.assertIn("__url__", out)


class KeywordTests(SimpleTestCase):
    def test_direct_threat_with_time_place(self):
        kw = keywords.detect(normalize("Tao sẽ đánh mày sau giờ học"))
        self.assertIn("violence", kw.categories)
        self.assertTrue(kw.has_imminent_harm)
        self.assertGreaterEqual(kw.score, 0.9)

    def test_no_diacritics_input(self):
        kw = keywords.detect(normalize("tao se danh may o cong truong"))
        self.assertIn("violence", kw.categories)
        self.assertIn("time_place", kw.categories)

    def test_no_false_positive_on_common_words(self):
        for text in ["Em đánh giá bài này rất hay", "Mình đi ngủ sớm", "Cô giáo đánh dấu bài tập"]:
            self.assertEqual(keywords.detect(normalize(text)).score, 0.0, text)

    def test_self_harm(self):
        kw = keywords.detect(normalize("em không muốn sống nữa"))
        self.assertTrue(kw.has_self_harm)

    def test_exclusion_and_privacy(self):
        self.assertIn("exclusion", keywords.detect(normalize("cả lớp đừng ai chơi với nó")).categories)
        kw = keywords.detect(normalize("tao có ảnh của mày, không nghe lời thì tao đăng lên"))
        self.assertIn("privacy", kw.categories)
        self.assertIn("extortion", kw.categories)


class RiskTests(SimpleTestCase):
    def test_pdf_example_1(self):
        # Mục 8.1 của đề tài: RiskScore = 0.732 -> Cao
        parts = {"T": 0.92, "S": 0.85, "K": 0.90, "F": 0.40, "H": 0.30}
        self.assertAlmostEqual(risk.compute_score(parts), 0.732, places=3)
        self.assertEqual(risk.decide(parts).level, "high")

    def test_thresholds(self):
        self.assertEqual(risk.level_from_score(0.349), "low")
        self.assertEqual(risk.level_from_score(0.35), "medium")
        self.assertEqual(risk.level_from_score(0.65), "high")
        self.assertEqual(risk.level_from_score(0.80), "urgent")

    def test_ablation_renormalizes(self):
        self.assertAlmostEqual(risk.compute_score({"T": 1.0, "K": 1.0}), 1.0)

    def test_overrides_only_raise(self):
        low = {"T": 0.1, "S": 0.1, "K": 0.0, "F": 0.2, "H": 0.0}
        d = risk.decide(low, is_sos=True)
        self.assertEqual((d.score_level, d.level), ("low", "urgent"))
        d = risk.decide(low, kw=keywords.detect(normalize("em muốn chết")))
        self.assertEqual(d.level, "urgent")
        d = risk.decide(low, priority="Critical")
        self.assertEqual(d.level, "high")
        high = {"T": 1, "S": 1, "K": 1, "F": 1, "H": 1}
        self.assertEqual(risk.decide(high, priority="Low").level, "urgent")


# ---------------------------------------------------------------- integration
class FakeSeverity:
    version = "fake-sev"

    def predict(self, text):
        bad = any(w in text for w in ("đánh", "chết"))
        return SeverityPrediction(0.9 if bad else 0.1, "Đe dọa" if bad else "Không liên quan",
                                  0.8, {"Đe dọa": 0.8 if bad else 0.1})


class FakeSentiment:
    version = "fake-sent"

    def negativity(self, text):
        return 0.9 if "đánh" in text else 0.1


@override_settings(AI_AUTO_ANALYZE=True, AI_ANALYZE_ASYNC=False)
class PipelineTests(TestCase):
    @classmethod
    def setUpTestData(cls):
        roles = {n: Role.objects.create(role_name=n) for n in
                 ["Student", "Teacher", "Student Affairs", "Admin", "Counselor"]}
        cls.cls_a = Class.objects.create(class_name="10A1")
        cls.student = User.objects.create(username="hs1", role=roles["Student"], student_class=cls.cls_a)
        cls.teacher = User.objects.create(username="gv1", role=roles["Teacher"], student_class=cls.cls_a)
        cls.ctsv = User.objects.create(username="ctsv", role=roles["Student Affairs"])
        cls.admin = User.objects.create(username="adm", role=roles["Admin"])
        cls.counselor = User.objects.create(username="tl", role=roles["Counselor"])

    def setUp(self):
        self.engine = AnalysisEngine(FakeSeverity(), FakeSentiment())
        set_engine(self.engine)
        self.addCleanup(set_engine, None)

    def make_case(self, text, **kw):
        kw.setdefault("reporter", self.student)
        kw.setdefault("incident_type", "Physical Violence")
        return Case.objects.create(description=text, **kw)

    def test_high_risk_case_saves_breakdown_audit_and_notifies(self):
        case = self.make_case("Bạn A nói sẽ đánh em sau giờ học")
        r = analyze_case(case)
        self.assertEqual(r.risk_level, "high")
        self.assertGreater(r.toxic_score, 0.8)
        self.assertTrue(any(h["category"] == "violence" for h in r.highlights))
        self.assertIn("fake-sev", r.model_version)
        self.assertEqual(ModelAudit.objects.filter(ai_result=r).count(), 1)
        self.assertTrue(CaseHistory.objects.filter(case=case, action="AI Analysis").exists())

        receivers = set(Notification.objects.filter(case=case).values_list("user__username", flat=True))
        self.assertEqual(receivers, {"gv1", "ctsv", "adm"})
        msg = Notification.objects.filter(case=case).first().content
        self.assertNotIn("đánh em", msg)  # không lộ nội dung phản ánh trong cảnh báo

    def test_sos_is_urgent_and_reaches_counselor(self):
        case = self.make_case("cứu em với", report_type="SOS")
        self.assertEqual(analyze_case(case).risk_level, "urgent")
        self.assertTrue(Notification.objects.filter(case=case, user=self.counselor).exists())

    def test_low_risk_no_notification_and_no_duplicate_on_rerun(self):
        low = self.make_case("Hôm nay lớp em học bài vui", incident_type="Other")
        self.assertEqual(analyze_case(low).risk_level, "low")
        self.assertFalse(Notification.objects.filter(case=low).exists())

        high = self.make_case("nó sẽ đánh em ở cổng trường")
        analyze_case(high)
        n = Notification.objects.filter(case=high).count()
        analyze_case(high)  # phân tích lại, mức không tăng -> không gửi lại
        self.assertEqual(Notification.objects.filter(case=high).count(), n)
        self.assertEqual(ModelAudit.objects.filter(ai_result__case=high).count(), 2)

    def test_assignee_notified_and_reporter_excluded(self):
        case = self.make_case("tao sẽ đánh mày", reporter=None)
        Assignment.objects.create(case=case, assignee=self.teacher)
        analyze_case(case)
        self.assertTrue(Notification.objects.filter(case=case, user=self.teacher).exists())

    def test_frequency_history_by_class_not_reporter(self):
        other = User.objects.create(username="hs2", student_class=self.cls_a)
        old = self.make_case("chuyện cũ", reporter=other)
        Case.objects.filter(pk=old.pk).update(created_at=timezone.now() - timedelta(days=30))
        self.make_case("hôm qua", reporter=other)
        case = self.make_case("hôm nay")
        self.assertEqual(count_frequency_history(case), (2, 1))
        self.assertEqual(count_frequency_history(self.make_case("ẩn danh", reporter=None)), (1, 0))

    def test_create_case_api_triggers_analysis_and_ai_api(self):
        with self.captureOnCommitCallbacks(execute=True):
            resp = self.client.post("/api/cases/create/", data=json.dumps({
                "description": "tao sẽ đánh mày sau giờ học", "user_id": self.student.id,
            }), content_type="application/json")
        self.assertEqual(resp.status_code, 201)
        case_id = resp.json()["case"]["id"]
        self.assertTrue(AIResult.objects.filter(case_id=case_id).exists())

        data = self.client.get(f"/api/ai/cases/{case_id}/").json()
        self.assertEqual(data["status"], "done")
        self.assertIn(data["result"]["risk_level"], ("high", "urgent"))
        self.assertEqual(self.client.get("/api/ai/cases/999999/").status_code, 404)

    def test_analyze_text_api(self):
        resp = self.client.post("/api/ai/analyze/", data=json.dumps({"text": "em muốn chết"}),
                                content_type="application/json")
        self.assertEqual(resp.status_code, 200)
        self.assertEqual(resp.json()["risk_level"], "urgent")
        self.assertEqual(self.client.post("/api/ai/analyze/", data="{}",
                                          content_type="application/json").status_code, 400)
