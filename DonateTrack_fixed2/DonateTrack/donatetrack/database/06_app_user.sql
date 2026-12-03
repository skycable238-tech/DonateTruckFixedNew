-- =====================================================================
-- DonateTrack - least-privilege application account (File 6 of 6)
-- Run as the MySQL admin (root) after files 01-05.
-- CHANGE THE PASSWORD before real use; it must match config/config.php.
-- =====================================================================
DROP USER IF EXISTS 'donatetrack_app'@'localhost';
CREATE USER 'donatetrack_app'@'localhost' IDENTIFIED BY 'DonateTrack_App#2026';

GRANT SELECT, INSERT, UPDATE, DELETE ON donatetrack.users               TO 'donatetrack_app'@'localhost';
GRANT SELECT, INSERT, UPDATE, DELETE ON donatetrack.donors              TO 'donatetrack_app'@'localhost';
GRANT SELECT, INSERT, UPDATE, DELETE ON donatetrack.donation_categories TO 'donatetrack_app'@'localhost';
-- No INSERT: new donations only through sp_record_donation.
GRANT SELECT, UPDATE, DELETE         ON donatetrack.donations           TO 'donatetrack_app'@'localhost';
-- Read only: releases only through sp_distribute_donation.
GRANT SELECT ON donatetrack.distributions      TO 'donatetrack_app'@'localhost';
-- Read only: audit rows only from the triggers (BR-07).
GRANT SELECT ON donatetrack.distribution_audit TO 'donatetrack_app'@'localhost';

GRANT EXECUTE ON PROCEDURE donatetrack.sp_record_donation     TO 'donatetrack_app'@'localhost';
GRANT EXECUTE ON PROCEDURE donatetrack.sp_distribute_donation TO 'donatetrack_app'@'localhost';
GRANT EXECUTE ON FUNCTION  donatetrack.fn_remaining_quantity  TO 'donatetrack_app'@'localhost';
GRANT EXECUTE ON FUNCTION  donatetrack.fn_category_total      TO 'donatetrack_app'@'localhost';
FLUSH PRIVILEGES;
