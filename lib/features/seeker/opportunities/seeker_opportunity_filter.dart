import 'seeker_opportunities_controller.dart';
import '../../../services/skill_service.dart';
/// فلاتر قائمة الفرص عند الباحث عن عمل.
class OpportunityFilter {
  const OpportunityFilter({
    this.minAmount,
    this.maxAmount,
    this.deadlineFrom,
    this.deadlineTo,
    this.skillIds = const {},
  });
  static const OpportunityFilter none = OpportunityFilter();

  /// ستوري 22: نطاق مبلغ الدفع (ريال). null = بدون حد.
  final double? minAmount;
  final double? maxAmount;
  
  /// ستوري 23: نطاق الموعد النهائي (يوم كامل). null = بدون حد.
  final DateTime? deadlineFrom;
  final DateTime? deadlineTo;
  
  /// ستوري 21: المهارات المطلوبة (ids). فاضية = بدون فلتر.
  final Set<String> skillIds;

  bool get isActive =>
      minAmount != null ||
      maxAmount != null ||
      deadlineFrom != null ||
      deadlineTo != null ||
            skillIds.isNotEmpty;

  bool matches(SeekerOpportunityItem item) {
    final amount = item.opportunity.paymentAmount;
    if (minAmount != null && amount < minAmount!) return false;
    if (maxAmount != null && amount > maxAmount!) return false;

    final d = item.opportunity.deadline;
    final day = DateTime(d.year, d.month, d.day);
    if (deadlineFrom != null && day.isBefore(deadlineFrom!)) return false;
    if (deadlineTo != null && day.isAfter(deadlineTo!)) return false;

    if (skillIds.isNotEmpty) {
      final catalog = SkillService.cachedCatalog ?? SkillCatalog.empty;
      final hasSkill = item.opportunity.requiredSkills.any(
        (skill) => skillIds.contains(catalog.idOf(skill)),
      );
      if (!hasSkill) return false;
    }
    return true;
  }
}