-- Nên dùng OUT cho p_message vì Procedure cần trả ngược thông báo xử lý cho Backend vaf OUT chuyên dùng để trả dữ liệu từ Procedure ra ngoài
-- Các bước chạy logic sau: Bắt đầu transaction -> lấy các tham số --> kiểm tra ví có bị khóa không --> Kiểm tra tồn kho --> Tính thành tiền --> Kiểm tra đủ tiền không --> nếu hợp lệ --> commit transaction
-- Trong trường hợp xảy ra 1 lỗi bất cứ thứ gì ở trên nó sẽ rollback và thông báo lỗi trên màn hình

DELIMITER //

CREATE PROCEDURE ProcessEquipmentPurchase(
    IN p_patient_id INT,
    IN p_product_id INT,
    IN p_quantity INT,
    OUT p_message VARCHAR(255)
)
BEGIN

    DECLARE v_stock INT;
    DECLARE v_price DECIMAL(18,2);
    DECLARE v_wallet_balance DECIMAL(18,2);
    DECLARE v_wallet_status VARCHAR(20);
    DECLARE v_total_amount DECIMAL(18,2);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_message = 'Lỗi hệ thống: Giao dịch đã bị hủy';
    END;

    START TRANSACTION;
    SELECT stock_quantity, price INTO v_stock, v_price FROM Products
    WHERE product_id = p_product_id;

    SELECT balance, status INTO v_wallet_balance, v_wallet_status FROM Wallets
    WHERE patient_id = p_patient_id;

    IF v_wallet_status = 'Inactive' THEN
        ROLLBACK;
        SET p_message = 'Thất bại: Ví đang bị khóa';
    ELSEIF p_quantity > v_stock THEN
        ROLLBACK;
        SET p_message = 'Thất bại: Kho không đủ sản phẩm';
    ELSE
        SET v_total_amount = p_quantity * v_price;
        IF v_wallet_balance < v_total_amount THEN
            ROLLBACK;
            SET p_message ='Thất bại: Số dư ví không đủ';
        ELSE
            UPDATE Products
            SET stock_quantity = stock_quantity - p_quantity
            WHERE product_id = p_product_id;

            UPDATE Wallets
            SET balance = balance - v_total_amount
            WHERE patient_id = p_patient_id;
            
            COMMIT;
            SET p_message ='Thành công: Đã xử lý đơn hàng';
        END IF;
    END IF;
END //

DELIMITER ;


-- (1) Mua hàng hợp lệ
CALL ProcessEquipmentPurchase(1, 101, 2, @msg); 
SELECT @msg;
-- (2) Lỗi Out of stock
CALL ProcessEquipmentPurchase(1, 101, 10, @msg);
SELECT @msg;
-- (3) Lỗi Insufficient funds
CALL ProcessEquipmentPurchase(1, 102, 5, @msg);
SELECT @msg;
-- (4) Lỗi Locked Account
CALL ProcessEquipmentPurchase(2, 101, 1, @msg);
SELECT @msg;