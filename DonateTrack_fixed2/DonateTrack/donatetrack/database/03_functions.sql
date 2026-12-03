-- =====================================================================
-- DonateTrack - Phase 3: stored functions (File 3 of 6)
-- Used by: donations.php, donation_view.php, my_donations.php,
--          reports.php, report_totals.php, sp_distribute_donation and
--          the triggers.
-- =====================================================================
USE donatetrack;
DROP FUNCTION IF EXISTS fn_remaining_quantity;
DROP FUNCTION IF EXISTS fn_category_total;

DELIMITER $$

-- Quantity of one donation that has not been released yet.
-- Returns NULL when the donation does not exist.
CREATE FUNCTION fn_remaining_quantity(p_donation_id INT UNSIGNED)
RETURNS DECIMAL(12,2)
NOT DETERMINISTIC
READS SQL DATA
BEGIN
  DECLARE v_remaining DECIMAL(12,2);
  SELECT d.quantity - COALESCE((SELECT SUM(x.quantity_released)
                                  FROM distributions x
                                 WHERE x.donation_id = d.donation_id), 0)
    INTO v_remaining
    FROM donations d
   WHERE d.donation_id = p_donation_id;
  RETURN v_remaining;
END$$

-- RECEIVED or DISTRIBUTED total of one category in a date range (FR-09).
-- Cancelled donations are not counted as received.
CREATE FUNCTION fn_category_total(p_category_id INT UNSIGNED, p_from DATE, p_to DATE, p_type VARCHAR(11))
RETURNS DECIMAL(14,2)
NOT DETERMINISTIC
READS SQL DATA
BEGIN
  DECLARE v_total DECIMAL(14,2) DEFAULT NULL;
  IF UPPER(p_type) = 'RECEIVED' THEN
    SELECT COALESCE(SUM(d.quantity), 0) INTO v_total
      FROM donations d
     WHERE d.category_id = p_category_id
       AND d.status <> 'CANCELLED'
       AND d.donation_date BETWEEN p_from AND p_to;
  ELSEIF UPPER(p_type) = 'DISTRIBUTED' THEN
    SELECT COALESCE(SUM(x.quantity_released), 0) INTO v_total
      FROM distributions x
      JOIN donations d ON d.donation_id = x.donation_id
     WHERE d.category_id = p_category_id
       AND x.distribution_date BETWEEN p_from AND p_to;
  END IF;
  RETURN v_total;
END$$

DELIMITER ;
