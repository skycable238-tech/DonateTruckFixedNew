-- =====================================================================
-- DonateTrack - Phase 3: stored procedures (File 4 of 6)
-- Each procedure owns its transaction: it commits everything or rolls
-- everything back and passes the error to the application (FR-12).
-- Do not CALL them inside another open transaction.
-- =====================================================================
USE donatetrack;
DROP PROCEDURE IF EXISTS sp_record_donation;
DROP PROCEDURE IF EXISTS sp_distribute_donation;

DELIMITER $$

-- Called by donation_form.php (Record Donation).  BR-01, BR-02, BR-05, BR-08
CREATE PROCEDURE sp_record_donation(
  IN  p_donor_id      INT UNSIGNED,
  IN  p_category_id   INT UNSIGNED,
  IN  p_quantity      DECIMAL(14,4),
  IN  p_donation_date DATE,
  IN  p_notes         VARCHAR(1000),
  IN  p_user_id       INT UNSIGNED,
  OUT p_donation_id   INT UNSIGNED)
SQL SECURITY DEFINER
BEGIN
  DECLARE v_donor_active    TINYINT DEFAULT NULL;
  DECLARE v_category_active TINYINT DEFAULT NULL;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  SET p_donation_id = NULL;
  START TRANSACTION;

  IF NOT EXISTS (SELECT 1 FROM users WHERE user_id = p_user_id AND is_active = 1
                  AND role IN ('COORDINATOR','VOLUNTEER')) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only an active volunteer or coordinator may record donations';
  END IF;
  IF p_quantity IS NULL OR p_quantity <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Quantity must be greater than 0';
  END IF;
  IF p_quantity <> ROUND(p_quantity, 2) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Quantity must have at most 2 decimals';
  END IF;
  IF p_donation_date IS NULL OR p_donation_date > CURDATE() THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Donation date cannot be in the future';
  END IF;
  IF CHAR_LENGTH(p_notes) > 500 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Notes must be 500 characters or fewer';
  END IF;

  -- Shared locks stop a deactivation from slipping in before the insert.
  SET v_donor_active    = (SELECT is_active FROM donors
                            WHERE donor_id = p_donor_id LOCK IN SHARE MODE);
  SET v_category_active = (SELECT is_active FROM donation_categories
                            WHERE category_id = p_category_id LOCK IN SHARE MODE);
  IF v_donor_active IS NULL OR v_category_active IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The selected donor or category does not exist';
  END IF;
  IF v_donor_active = 0 OR v_category_active = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Donor/Category is inactive';
  END IF;

  INSERT INTO donations (donor_id, category_id, recorded_by, donation_date, quantity, status, notes)
  VALUES (p_donor_id, p_category_id, p_user_id, p_donation_date, p_quantity, 'RECORDED',
          NULLIF(TRIM(p_notes), ''));
  SET p_donation_id = LAST_INSERT_ID();

  COMMIT;
END$$

-- Called by donation_action.php (Distribute form).  BR-01, BR-04, BR-05, BR-08
-- The AFTER INSERT trigger updates the donation status and writes the audit row.
CREATE PROCEDURE sp_distribute_donation(
  IN p_donation_id       INT UNSIGNED,
  IN p_recipient_name    VARCHAR(500),
  IN p_recipient_area    VARCHAR(500),
  IN p_quantity          DECIMAL(14,4),
  IN p_distribution_date DATE,
  IN p_user_id           INT UNSIGNED,
  IN p_remarks           VARCHAR(500))
SQL SECURITY DEFINER
BEGIN
  DECLARE v_status        VARCHAR(20) DEFAULT NULL;
  DECLARE v_donation_date DATE;
  DECLARE v_remaining     DECIMAL(12,2);
  DECLARE v_msg           VARCHAR(128);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;

  IF NOT EXISTS (SELECT 1 FROM users WHERE user_id = p_user_id AND is_active = 1
                  AND role = 'COORDINATOR') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only an active coordinator may distribute donations';
  END IF;

  -- Row lock: a second release of the same donation waits here.
  -- (A "not found" sets no row; the variables stay NULL.)
  BEGIN
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_status = NULL;
    SELECT status, donation_date INTO v_status, v_donation_date
      FROM donations WHERE donation_id = p_donation_id FOR UPDATE;
  END;

  IF v_status IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Donation not found';
  END IF;
  IF v_status NOT IN ('VERIFIED','PARTIAL') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only VERIFIED or PARTIAL donations can be distributed';
  END IF;
  IF TRIM(COALESCE(p_recipient_name,'')) = '' OR CHAR_LENGTH(p_recipient_name) > 120 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Recipient name is required (max 120 characters)';
  END IF;
  IF TRIM(COALESCE(p_recipient_area,'')) = '' OR CHAR_LENGTH(p_recipient_area) > 120 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Recipient area is required (max 120 characters)';
  END IF;
  IF p_quantity IS NULL OR p_quantity <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Quantity must be greater than 0';
  END IF;
  IF p_quantity <> ROUND(p_quantity, 2) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Quantity must have at most 2 decimals';
  END IF;
  IF p_distribution_date IS NULL OR p_distribution_date < v_donation_date THEN
    SET v_msg = CONCAT('Distribution date cannot be earlier than the donation date (', v_donation_date, ')');
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
  END IF;
  IF CHAR_LENGTH(p_remarks) > 255 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Remarks must be 255 characters or fewer';
  END IF;

  SET v_remaining = fn_remaining_quantity(p_donation_id);
  IF p_quantity > v_remaining THEN
    SET v_msg = CONCAT('Quantity exceeds the remaining amount (', v_remaining, ' left). Nothing was saved.');
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
  END IF;

  INSERT INTO distributions (donation_id, released_by, recipient_name, recipient_area,
                             quantity_released, distribution_date, remarks)
  VALUES (p_donation_id, p_user_id, TRIM(p_recipient_name), TRIM(p_recipient_area),
          p_quantity, p_distribution_date, NULLIF(TRIM(p_remarks), ''));

  COMMIT;
END$$

DELIMITER ;
