<?php
require_once __DIR__ . '/includes/auth.php';
$u = require_role(['COORDINATOR']);
$reports = require __DIR__ . '/includes/report_queries.php';
$pageTitle = 'Reports';
include __DIR__ . '/includes/header.php';
?>
<h1 class="h3 mb-3">Reports</h1>
<?php foreach ($reports as [$title, $about, $sql]):
    try { $rows = q_all($sql); $err = ''; } catch (mysqli_sql_exception $e) { $rows = []; $err = db_message($e); } ?>
<div class="card mb-4"><div class="card-header"><strong><?= e($title) ?></strong><div class="text-muted small"><?= e($about) ?></div></div>
  <?php if ($err): ?><div class="alert alert-danger m-3"><?= e($err) ?></div><?php elseif (!$rows): ?><div class="card-body text-muted">No rows.</div><?php else: ?>
  <div class="table-responsive"><table class="table table-sm table-hover mb-0">
    <thead><tr><?php foreach (array_keys($rows[0]) as $h): ?><th><?= e(ucfirst(str_replace('_', ' ', $h))) ?></th><?php endforeach; ?></tr></thead><tbody>
    <?php foreach ($rows as $r): ?><tr><?php foreach ($r as $v): ?><td><?= e($v) ?></td><?php endforeach; ?></tr><?php endforeach; ?>
    </tbody></table></div>
  <?php endif; ?>
  <details class="card-footer small"><summary>SQL</summary><pre class="mb-0"><?= e($sql) ?></pre></details></div>
<?php endforeach; ?>
<?php include __DIR__ . '/includes/footer.php'; ?>
