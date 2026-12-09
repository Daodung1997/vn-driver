-- ============================================================================
-- Migration 015: Ensure every fleet vehicle has a Fixed Default Driver
-- So selecting any vehicle in Dispatch auto-populates its default chauffeur,
-- and selecting someone else automatically records driver substitution.
-- ============================================================================

DO $$
DECLARE
    u_drv_truong_spare UUID := '44444444-4444-4444-8444-444444444410';
    u_drv_tinh UUID := '44444444-4444-4444-8444-444444444506';
    u_drv_duc UUID := '44444444-4444-4444-8444-444444444505';
    u_drv_expired_test UUID := '44444444-4444-4444-8444-444444444412';
    fallback_driver_id UUID;
BEGIN
    UPDATE vehicles
    SET fixed_driver_id = u_drv_truong_spare
    WHERE id = '66666666-6666-4666-8666-666666666605'
      AND fixed_driver_id IS NULL
      AND EXISTS (SELECT 1 FROM users WHERE id = u_drv_truong_spare);

    UPDATE vehicles
    SET fixed_driver_id = u_drv_duc
    WHERE id = '66666666-6666-4666-8666-666666666606'
      AND fixed_driver_id IS NULL
      AND EXISTS (SELECT 1 FROM users WHERE id = u_drv_duc);

    UPDATE vehicles
    SET fixed_driver_id = u_drv_tinh
    WHERE id = '66666666-6666-4666-8666-666666666613'
      AND fixed_driver_id IS NULL
      AND EXISTS (SELECT 1 FROM users WHERE id = u_drv_tinh);

    UPDATE vehicles
    SET fixed_driver_id = u_drv_expired_test
    WHERE id = '66666666-6666-4666-8666-666666666614'
      AND fixed_driver_id IS NULL
      AND EXISTS (SELECT 1 FROM users WHERE id = u_drv_expired_test);

    SELECT id INTO fallback_driver_id
    FROM users
    WHERE role = 'DRIVER' AND is_active = TRUE
    ORDER BY created_at ASC
    LIMIT 1;

    IF fallback_driver_id IS NOT NULL THEN
        UPDATE vehicles
        SET fixed_driver_id = fallback_driver_id
        WHERE fixed_driver_id IS NULL;
    END IF;
END $$;
