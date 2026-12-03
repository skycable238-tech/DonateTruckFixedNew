-- =====================================================================
-- DonateTrack - Phase 3: triggers (File 5 of 6)
-- The proposal's trigger plan, plus trg_donations_au_audit so that
-- verify and cancel also leave an audit row (BR-07). MySQL allows one
-- event per trigger, so trg_audit_no_change is an UPDATE and a DELETE
-- trigger. @app_user_id is set by the application before verify/cancel.
-- =====================================================================
USE donatetrack;
DROP TRIGGER IF EXISTS trg_donations_bu_status;
DROP TRIGGER IF EXISTS trg_donations_au_audit;
DROP TRIGGER IF EXISTS trg_distributions_ai;
DROP TRIGGER IF EXISTS trg_audit_no_change_bu;
DROP TRIGGER IF EXISTS trg_audit_no_change_bd;

DELIMITER $$

-- BR-02, BR-03, BR-04, BR-05, BR-08: guards every UPDATE of a donation.
CREATE TRIGGER trg_donations_bu_status
BEFORE UPDATE ON donations
FOR EACH ROW
BEGIN
  DECLARE v_msg VARCHAR(128);
  DECLARE v_remaining DECIMAL(12,2);

  IF NEW.status <> OLD.status THEN
    IF NOT (   (OLD.status = 'RECORDED' AND NEW.status IN ('VERIFIED','CANCELLED'))
            OR (OLD.status = 'VERIFIED' AND NEW.status IN ('PARTIAL','DISTRIBUTED','CANCELLED'))
            OR (OLD.status = 'PARTIAL'  AND NEW.status = 'DISTRIBUTED')) THEN
      SET v_msg = CONCAT('Invalid status change: ', OLD.status, ' cannot become ', NEW.status);
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
    END IF;

    IF NEW.status IN ('VERIFIED','CANCELLED') AND NOT EXISTS (
         SELECT 1 FROM users WHERE user_id = @app_user_id AND is_active = 1 AND role = 'COORDINATOR') THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only an active coordinator may verify or cancel';
    END IF;

    IF NEW.status = 'CANCELLED' THEN
      IF TRIM(COALESCE(NEW.cancel_reason,'')) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A reason is required to cancel a donation';
      END IF;
      IF EXISTS (SELECT 1 FROM distributions WHERE donation_id = OLD.donation_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A donation with distributions cannot be cancelled';
      END IF;
    END IF;

    -- PARTIAL / DISTRIBUTED must agree with the releases actually saved.
    IF NEW.status IN ('PARTIAL','DISTRIBUTED') THEN
      SET v_remaining = fn_remaining_quantity(OLD.donation_id);
      IF (NEW.status = 'DISTRIBUTED' AND v_remaining <> 0)
         OR (NEW.status = 'PARTIAL' AND (v_remaining <= 0 OR v_remaining >= OLD.quantity)) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Status does not match the distributed quantity';
      END IF;
    END IF;
  END IF;

  -- Donation details are frozen once the donation leaves RECORDED.
  IF NEW.donor_id <> OLD.donor_id OR NEW.category_id <> OLD.category_id
     OR NEW.quantity <> OLD.quantity OR NEW.donation_date <> OLD.donation_date
     OR NEW.recorded_by <> OLD.recorded_by THEN
    IF OLD.status <> 'RECORDED' THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Donation details can only be changed while RECORDED';
    END IF;
    IF NEW.donation_date > CURDATE() THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Donation date cannot be in the future';
    END IF;
    IF (NEW.donor_id <> OLD.donor_id AND NOT EXISTS
          (SELECT 1 FROM donors WHERE donor_id = NEW.donor_id AND is_active = 1))
       OR (NEW.category_id <> OLD.category_id AND NOT EXISTS
          (SELECT 1 FROM donation_categories WHERE category_id = NEW.category_id AND is_active = 1)) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Donor/Category is inactive';
    END IF;
  END IF;
END$$

-- BR-07: audit row for verify and cancel (releases are logged below).
CREATE TRIGGER trg_donations_au_audit
AFTER UPDATE ON donations
FOR EACH ROW
BEGIN
  IF NEW.status <> OLD.status AND NEW.status IN ('VERIFIED','CANCELLED') THEN
    INSERT INTO distribution_audit (donation_id, distribution_id, performed_by, action,
                                    old_status, new_status, quantity_change)
    VALUES (NEW.donation_id, NULL, @app_user_id,
            IF(NEW.status = 'VERIFIED', 'VERIFY', 'CANCEL'), OLD.status, NEW.status, NULL);
  END IF;
END$$

-- BR-04, BR-07: after each release set the status and log it.
CREATE TRIGGER trg_distributions_ai
AFTER INSERT ON distributions
FOR EACH ROW
BEGIN
  DECLARE v_old VARCHAR(20);
  DECLARE v_new VARCHAR(20);
  DECLARE v_remaining DECIMAL(12,2);

  SET v_old = (SELECT status FROM donations WHERE donation_id = NEW.donation_id);
  IF v_old NOT IN ('VERIFIED','PARTIAL') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only VERIFIED or PARTIAL donations can be distributed';
  END IF;

  SET v_remaining = fn_remaining_quantity(NEW.donation_id);
  IF v_remaining < 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Total distributed may not exceed the donated quantity';
  END IF;

  SET v_new = IF(v_remaining = 0, 'DISTRIBUTED', 'PARTIAL');
  IF v_new <> v_old THEN
    UPDATE donations SET status = v_new WHERE donation_id = NEW.donation_id;
  END IF;

  INSERT INTO distribution_audit (donation_id, distribution_id, performed_by, action,
                                  old_status, new_status, quantity_change)
  VALUES (NEW.donation_id, NEW.distribution_id, NEW.released_by, 'DISTRIBUTE',
          v_old, v_new, NEW.quantity_released);
END$$

-- BR-07: the audit trail is append-only, even for the administrator.
CREATE TRIGGER trg_audit_no_change_bu
BEFORE UPDATE ON distribution_audit
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Audit rows cannot be modified';
END$$

CREATE TRIGGER trg_audit_no_change_bd
BEFORE DELETE ON distribution_audit
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Audit rows cannot be deleted';
END$$

DELIMITER ;
