<?php
/** Phase 3 complex queries shown on reports.php: [title, explanation, SQL]. */
return [
    'stock' => ['Stock waiting for release',
        'CTE + stored function: open donations that still have goods on hand, oldest first.',
        "WITH stock AS (
  SELECT d.donation_id, d.donor_id, d.category_id, d.donation_date, d.status,
         fn_remaining_quantity(d.donation_id) AS remaining
  FROM donations d
  WHERE d.status IN ('VERIFIED','PARTIAL')
)
SELECT s.donation_id, dn.donor_name, c.category_name, s.remaining, c.unit, s.status,
       DATEDIFF(CURDATE(), s.donation_date) AS days_waiting
FROM stock s
JOIN donors dn ON dn.donor_id = s.donor_id
JOIN donation_categories c ON c.category_id = s.category_id
WHERE s.remaining > 0
ORDER BY days_waiting DESC, s.donation_id"],
    'donors' => ['Donor ranking',
        'Aggregation + window function RANK(): donors by number of non-cancelled donations (units differ, so quantities are not added).',
        "SELECT RANK() OVER (ORDER BY COUNT(d.donation_id) DESC) AS donor_rank,
       dn.donor_name, dn.donor_type,
       COUNT(d.donation_id) AS donations,
       COUNT(DISTINCT d.category_id) AS categories,
       MAX(d.donation_date) AS last_donation
FROM donors dn
JOIN donations d ON d.donor_id = dn.donor_id AND d.status <> 'CANCELLED'
GROUP BY dn.donor_id, dn.donor_name, dn.donor_type
ORDER BY donor_rank, dn.donor_name"],
    'areas' => ['Releases by area and category',
        'Three-table JOIN with GROUP BY: how much of each category reached each area.',
        "SELECT x.recipient_area, c.category_name, SUM(x.quantity_released) AS total_released, c.unit,
       COUNT(*) AS releases, MAX(x.distribution_date) AS latest_release
FROM distributions x
JOIN donations d ON d.donation_id = x.donation_id
JOIN donation_categories c ON c.category_id = d.category_id
GROUP BY x.recipient_area, c.category_id, c.category_name, c.unit
ORDER BY x.recipient_area, c.category_name"],
    'idle' => ['Active categories with little released',
        'Correlated subqueries + HAVING: active categories where less than half of the received goods have been released.',
        "SELECT c.category_name, c.unit,
       fn_category_total(c.category_id, '1000-01-01', '9999-12-31', 'RECEIVED') AS received,
       fn_category_total(c.category_id, '1000-01-01', '9999-12-31', 'DISTRIBUTED') AS distributed
FROM donation_categories c
WHERE c.is_active = 1
  AND EXISTS (SELECT 1 FROM donations d WHERE d.category_id = c.category_id AND d.status <> 'CANCELLED')
HAVING distributed < received * 0.5
ORDER BY c.category_name"],
];
