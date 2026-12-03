<?php
/**
 * Application workflows (Phase 3). Record and distribute run in stored procedures;
 * status rules and audit rows are enforced by triggers. PHP only checks input format
 * for friendly messages; the database is the final authority.
 */
class BusinessRuleError extends RuntimeException {}

function today(): string { return date('Y-m-d'); }

/** Validate donation form input (BR-01, BR-05) and active donor/category (BR-02). Returns list of errors. */
function validate_donation(array $in, ?array $orig = null): array {
    $err = [];
    if ($in['donor_id'] <= 0)    $err[] = 'Choose a donor.';
    if ($in['category_id'] <= 0) $err[] = 'Choose a category.';
    if ($in['quantity'] === '') {
        $err[] = 'Quantity must be greater than 0';
    } elseif (!is_numeric($in['quantity'])) {
        $err[] = 'Quantity must be a number, for example 25 or 12.5.';
    } elseif ((float)$in['quantity'] <= 0) {
        $err[] = 'Quantity must be greater than 0';
    } elseif (!valid_qty($in['quantity'])) {
        $err[] = 'Quantity must be a number with at most 2 decimals.';
    }
    if (!valid_date($in['donation_date'])) $err[] = 'Enter a valid donation date.';
    elseif ($in['donation_date'] > today())  $err[] = 'Donation date cannot be in the future.';        // BR-05
    if (mb_strlen($in['notes']) > 500) $err[] = 'Notes must be 500 characters or fewer.';
    if (!$err) {
        $d = q_one('SELECT is_active FROM donors WHERE donor_id = ?', 'i', [$in['donor_id']]);
        $c = q_one('SELECT is_active FROM donation_categories WHERE category_id = ?', 'i', [$in['category_id']]);
        if (!$d || !$c) $err[] = 'The selected donor or category does not exist.';
        else {
            // BR-02. When editing, an unchanged donor/category that was deactivated later is still allowed
            // (the database trigger applies the same rule), so notes and date can still be corrected.
            $donorBad = !(int)$d['is_active'] && !($orig && (int)$orig['donor_id'] === $in['donor_id']);
            $catBad   = !(int)$c['is_active'] && !($orig && (int)$orig['category_id'] === $in['category_id']);
            if ($donorBad || $catBad) $err[] = 'Donor/Category is inactive';
        }
    }
    return $err;
}

function with_transaction(callable $fn) {
    $db = db();
    $db->begin_transaction();
    try {
        $res = $fn($db);
        $db->commit();
        return $res;
    } catch (Throwable $e) {
        $db->rollback();
        throw $e;
    }
}

/** Remember what a workflow sent to MySQL and what changed (demo evidence panel). */
function remember_evidence(int $id, string $sql, ?array $before, int $auditAfter): void {
    $_SESSION['evidence'] = ['donation_id' => $id, 'sql' => $sql, 'before' => $before, 'after' => snapshot($id),
        'audit' => q_all('SELECT audit_id, action, old_status, new_status, quantity_change FROM distribution_audit
                          WHERE donation_id = ? AND audit_id > ? ORDER BY audit_id', 'ii', [$id, $auditAfter])];
}
function snapshot(int $id): ?array {
    return q_one('SELECT status, quantity, fn_remaining_quantity(donation_id) AS remaining FROM donations WHERE donation_id = ?', 'i', [$id]);
}
function last_audit_id(): int { return (int)q_one('SELECT COALESCE(MAX(audit_id), 0) AS n FROM distribution_audit')['n']; }

/** FR-05 / FR-12: CALL sp_record_donation. The procedure owns its transaction. */
function record_donation(array $in, int $userId): int {
    $audit = last_audit_id();
    q_exec('CALL sp_record_donation(?,?,?,?,?,?, @new_donation_id)', 'iisssi',
        [$in['donor_id'], $in['category_id'], $in['quantity'], $in['donation_date'], $in['notes'], $userId]);
    $id = (int)q_one('SELECT @new_donation_id AS id')['id'];
    remember_evidence($id, 'CALL sp_record_donation(?,?,?,?,?,?, @new_donation_id)', null, $audit);
    return $id;
}

function lock_donation(int $id): array {
    $d = q_one('SELECT donation_id, status, donation_date, quantity, recorded_by FROM donations WHERE donation_id = ? FOR UPDATE', 'i', [$id]);
    if (!$d) throw new BusinessRuleError('Donation not found.');
    return $d;
}

/** Verify / cancel: trg_donations_bu_status checks the change, trg_donations_au_audit logs it. */
function change_status(int $id, string $to, int $userId, ?string $reason = null): void {
    $audit = last_audit_id(); $before = snapshot($id);
    if (!$before) throw new BusinessRuleError('Donation not found.');
    // A no-op update would not fire a status rule, so reject a repeated action here.
    if ($before['status'] === $to) throw new BusinessRuleError("Invalid status change: $to cannot become $to.");
    q_exec('SET @app_user_id = ?', 'i', [$userId]);
    try {
        q_exec('UPDATE donations SET status = ?, cancel_reason = ? WHERE donation_id = ?', 'ssi', [$to, $reason, $id]);
    } finally {
        db()->query('SET @app_user_id = NULL');
    }
    remember_evidence($id, 'UPDATE donations SET status = ?, cancel_reason = ? WHERE donation_id = ?', $before, $audit);
}

function remaining_of(int $donationId): string {
    return q_one('SELECT fn_remaining_quantity(?) AS remaining', 'i', [$donationId])['remaining'] ?? '0';
}

/** FR-07 / FR-12: CALL sp_distribute_donation; trg_distributions_ai sets the status and logs it. */
function distribute(int $id, array $in, int $userId): string {
    // Format checks only, so MySQL never has to guess at malformed text.
    if ($in['quantity'] === '' || !is_numeric($in['quantity']) || (float)$in['quantity'] <= 0) throw new BusinessRuleError('Quantity must be greater than 0');
    if (!valid_qty($in['quantity'])) throw new BusinessRuleError('Quantity must be a number with at most 2 decimals.');
    if (!valid_date($in['distribution_date'])) throw new BusinessRuleError('Enter a valid distribution date.');
    $audit = last_audit_id(); $before = snapshot($id);
    q_exec('CALL sp_distribute_donation(?,?,?,?,?,?,?)', 'issssis',
        [$id, $in['recipient_name'], $in['recipient_area'], $in['quantity'], $in['distribution_date'], $userId, $in['remarks']]);
    remember_evidence($id, 'CALL sp_distribute_donation(?,?,?,?,?,?,?)', $before, $audit);
    return snapshot($id)['status'];
}
