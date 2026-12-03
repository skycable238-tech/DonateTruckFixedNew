<?php
// Screen 8 (FR-10): read-only audit trail of releases and status changes.
require_once __DIR__ . '/includes/auth.php';
$u = require_role(['COORDINATOR']);

$action = get('action'); $donationId = (int)get('donation_id'); $from = get('from'); $to = get('to');
$page = max(1, (int)get('page')); $per = cfg('per_page');
$where = ['1=1']; $types = ''; $params = [];
if (in_array($action, ['VERIFY', 'CANCEL', 'DISTRIBUTE'], true)) { $where[] = 'a.action = ?'; $types .= 's'; $params[] = $action; }
if ($donationId > 0) { $where[] = 'a.donation_id = ?'; $types .= 'i'; $params[] = $donationId; }
if (valid_date($from)) { $where[] = 'a.performed_at >= ?'; $types .= 's'; $params[] = $from; }
if (valid_date($to))   { $where[] = 'a.performed_at < DATE_ADD(?, INTERVAL 1 DAY)'; $types .= 's'; $params[] = $to; }
$w = implode(' AND ', $where);

$total = (int)q_one("SELECT COUNT(*) AS n FROM distribution_audit a WHERE $w", $types, $params)['n'];
$pages = max(1, (int)ceil($total / $per)); $page = min($page, $pages);
$rows = q_all(
    "SELECT a.audit_id, a.performed_at, usr.full_name, a.action, a.donation_id, dn.donor_name, c.category_name, c.unit,
            a.old_status, a.new_status, a.quantity_change, x.recipient_name
     FROM distribution_audit a
     JOIN users usr ON usr.user_id = a.performed_by
     JOIN donations d ON d.donation_id = a.donation_id
     JOIN donors dn ON dn.donor_id = d.donor_id
     JOIN donation_categories c ON c.category_id = d.category_id
     LEFT JOIN distributions x ON x.distribution_id = a.distribution_id
     WHERE $w ORDER BY a.audit_id DESC LIMIT ? OFFSET ?", $types . 'ii', array_merge($params, [$per, ($page - 1) * $per]));

$pageTitle = 'Audit Trail';
include __DIR__ . '/includes/header.php';
?>
<h1 class="h3 mb-3">Distribution audit trail</h1>
<form class="row g-2 mb-3 align-items-end" method="get">
  <div class="col-md-3"><label class="form-label small mb-0" for="action">Action</label><select class="form-select" id="action" name="action"><option value="">All actions</option>
    <?php foreach (['VERIFY', 'CANCEL', 'DISTRIBUTE'] as $a): ?><option <?= $action === $a ? 'selected' : '' ?>><?= $a ?></option><?php endforeach; ?></select></div>
  <div class="col-md-2"><label class="form-label small mb-0" for="donation_id">Donation #</label><input class="form-control" type="number" min="1" id="donation_id" name="donation_id" value="<?= $donationId ?: '' ?>"></div>
  <div class="col-md-2"><label class="form-label small mb-0" for="from">From</label><input class="form-control" type="date" id="from" name="from" value="<?= e($from) ?>"></div>
  <div class="col-md-2"><label class="form-label small mb-0" for="to">To</label><input class="form-control" type="date" id="to" name="to" value="<?= e($to) ?>"></div>
  <div class="col-md-3"><button class="btn btn-secondary">Apply</button> <a class="btn btn-outline-secondary" href="audit.php">Reset</a></div>
</form>
<div class="card"><div class="table-responsive"><table class="table table-sm table-hover align-middle mb-0">
  <thead><tr><th>#</th><th>When</th><th>Who</th><th>Action</th><th>Donation</th><th>Status change</th><th class="text-end">Qty</th><th>Recipient</th></tr></thead><tbody>
  <?php foreach ($rows as $r): ?>
    <tr><td><?= (int)$r['audit_id'] ?></td><td><?= e($r['performed_at']) ?></td><td><?= e($r['full_name']) ?></td><td><?= e($r['action']) ?></td>
      <td><a href="donation_view.php?id=<?= (int)$r['donation_id'] ?>">#<?= (int)$r['donation_id'] ?></a> <?= e($r['donor_name']) ?> (<?= e($r['category_name']) ?>)</td>
      <td><?= e($r['old_status']) ?> &rarr; <?= e($r['new_status']) ?></td>
      <td class="text-end"><?= $r['quantity_change'] === null ? '-' : fmt_qty($r['quantity_change']) . ' ' . e($r['unit']) ?></td><td><?= e($r['recipient_name'] ?? '-') ?></td></tr>
  <?php endforeach; if (!$rows): ?><tr><td colspan="8" class="text-center text-muted py-4">No audit rows yet. Verify, cancel or distribute a donation to create one.</td></tr><?php endif; ?>
  </tbody></table></div></div>
<?php include __DIR__ . '/includes/pager.php'; ?>
<?php include __DIR__ . '/includes/footer.php'; ?>
