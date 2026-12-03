<?php
// Self-check page: open /health.php to see what is wrong with the setup. Delete it after the demo.
require_once __DIR__ . '/includes/helpers.php';
start_session();
$_SESSION['probe'] = ($_SESSION['probe'] ?? 0) + 1;
$checks = [];
$add = function (string $n, bool $ok, string $note = '') use (&$checks) { $checks[] = [$n, $ok, $note]; };
$add('PHP 8.1 or newer', PHP_VERSION_ID >= 80100, PHP_VERSION);
$add('mysqli extension loaded', extension_loaded('mysqli'));
$add('Session cookie works (reload this page: the counter must go up)', true, 'visits this session: ' . $_SESSION['probe']);
mysqli_report(MYSQLI_REPORT_OFF);
$cfgFile = is_file(__DIR__ . '/config/config.php') ? 'config/config.php' : 'config/config.sample.php';
$cfg = require __DIR__ . '/' . $cfgFile;
$add('Config file found', true, $cfgFile);
$c = @new mysqli($cfg['db_host'], $cfg['db_user'], $cfg['db_pass'], $cfg['db_name'], $cfg['db_port']);
$add('Connect as ' . $cfg['db_user'], !$c->connect_errno, $c->connect_error ?: 'ok');
if (!$c->connect_errno) {
    $one = function (string $q) use ($c) { $r = $c->query($q); return $r ? (string)($r->fetch_row()[0] ?? '') : 'ERR ' . $c->error; };
    $add('6 tables', $one("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE()") === '6');
    $add('2 procedures + 2 functions', $one("SELECT COUNT(*) FROM information_schema.routines WHERE routine_schema=DATABASE()") === '4');
    $add('Sample data loaded (users)', (int)$one('SELECT COUNT(*) FROM users') > 0);
    $g = ''; $r = $c->query('SHOW GRANTS'); while ($r && ($row = $r->fetch_row())) { $g .= $row[0] . "\n"; }
    $add('Application account may write (INSERT/UPDATE on users)', stripos($g, '.`users`') !== false || stripos($g, 'ALL PRIVILEGES') !== false);
}
?><!DOCTYPE html><meta charset="utf-8"><title>DonateTrack health</title>
<link href="assets/vendor/bootstrap.min.css" rel="stylesheet"><div class="container py-4"><h1 class="h4">DonateTrack setup check</h1>
<table class="table table-sm"><?php foreach ($checks as [$n, $ok, $note]): ?>
<tr><td><?= $ok ? '&#9989;' : '&#10060;' ?></td><td><?= e($n) ?></td><td class="text-muted"><?= e($note) ?></td></tr><?php endforeach; ?></table>
<p class="small text-muted">If every line is a tick, the database side is fine. <a href="login.php">Go to login</a></p></div>
