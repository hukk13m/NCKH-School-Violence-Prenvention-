from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('ai_engine', '0004_airesult_frequency_score_airesult_history_score_and_more'),
    ]

    operations = [
        migrations.AddField(
            model_name='airesult',
            name='confidence',
            field=models.FloatField(blank=True, null=True, help_text='Xác suất của nhãn AI chọn (0-1). Độ chắc chắn của model, không phải xác suất đúng.'),
        ),
        migrations.AddField(
            model_name='airesult',
            name='needs_review',
            field=models.BooleanField(default=False, help_text='AI không chắc chắn (độ tự tin thấp hơn ngưỡng) -> cần người duyệt.'),
        ),
        migrations.AddField(
            model_name='airesult',
            name='probabilities',
            field=models.JSONField(blank=True, default=dict, help_text="Xác suất từng nhãn hành vi, ví dụ {'Đe dọa': 0.71, ...}"),
        ),
        migrations.AddField(
            model_name='airesult',
            name='flags',
            field=models.JSONField(blank=True, default=dict, help_text="Cờ khẩn cấp: {'tu_hai': {'name': 'Nguy cơ tự hại', 'prob': 0.93}, ...}"),
        ),
        migrations.AddField(
            model_name='airesult',
            name='escalated_by',
            field=models.JSONField(blank=True, default=list, help_text='Các cờ đã nâng mức rủi ro theo quy tắc an toàn'),
        ),
        migrations.AddField(
            model_name='airesult',
            name='engine',
            field=models.CharField(blank=True, default='', max_length=30),
        ),
    ]
