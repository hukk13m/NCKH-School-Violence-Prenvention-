"""Thông báo khi phân công và khi vụ đổi trạng thái, kể cả khi thao tác trong trang admin."""
from django.db.models.signals import post_save, pre_save
from django.dispatch import receiver

from communications import notify

from .models import Assignment, Case


@receiver(pre_save, sender=Case)
def _remember_status(sender, instance, raw=False, **kwargs):
    instance._old_status = None
    if instance.pk and not raw:
        instance._old_status = Case.objects.filter(pk=instance.pk).values_list("status", flat=True).first()


@receiver(post_save, sender=Case)
def _status_notification(sender, instance, created, raw=False, **kwargs):
    old = getattr(instance, "_old_status", None)
    if not created and not raw and old and old != instance.status:
        notify.status_changed(instance, old)


@receiver(post_save, sender=Assignment)
def _assignment_notification(sender, instance, created, raw=False, **kwargs):
    if created and not raw:
        notify.assignment_created(instance)
