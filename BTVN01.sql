CREATE SCHEMA SESSION12_DB;
USE SESSION12_DB;
USE ecommerce;
-- 1. Bảng customers (Khách hàng)
CREATE TABLE customers (
    customer_id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(255) NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    phone VARCHAR(20),
    address TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 2. Bảng orders (Đơn hàng)
CREATE TABLE orders (
    order_id INT PRIMARY KEY AUTO_INCREMENT,
    customer_id INT NOT NULL,
    order_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    total_amount DECIMAL(10,2) DEFAULT 0,
    status ENUM('Pending', 'Completed', 'Cancelled') DEFAULT 'Pending',
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE
);

-- 3. Bảng products (Sản phẩm)
CREATE TABLE products (
    product_id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(255) NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    description TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 4. Bảng order_items (Chi tiết đơn hàng)
CREATE TABLE order_items (
    order_item_id INT PRIMARY KEY AUTO_INCREMENT,
    order_id INT NOT NULL,
    product_id INT NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    price DECIMAL(10,2) NOT NULL,
    FOREIGN KEY (order_id) REFERENCES orders(order_id) ON DELETE CASCADE,
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

-- 5. Bảng inventory (Kho hàng)
CREATE TABLE inventory (
    product_id INT PRIMARY KEY,
    stock_quantity INT NOT NULL CHECK (stock_quantity >= 0),
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE
);

-- 6. Bảng payments (Thanh toán)
CREATE TABLE payments (
    payment_id INT PRIMARY KEY AUTO_INCREMENT,
    order_id INT NOT NULL,
    payment_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    amount DECIMAL(10,2) NOT NULL,
    payment_method ENUM('Credit Card', 'PayPal', 'Bank Transfer', 'Cash') NOT NULL,
    status ENUM('Pending', 'Completed', 'Failed') DEFAULT 'Pending',
    FOREIGN KEY (order_id) REFERENCES orders(order_id) ON DELETE CASCADE
);
 
 
-- A: Tạo Trigger kiểm tra số lượng tồn kho trước khi thêm sản phẩm vào order_items. Nếu không đủ, báo lỗi SQLSTATE '45000'.
DELIMITER //
CREATE TRIGGER tg_order_items
BEFORE INSERT ON order_items
FOR EACH ROW
BEGIN 
         DECLARE current_stock INT;
         
		-- LẤY SỐ LƯỢNG TỒN KHO CỦA SẢN PHẨM 
        SELECT  stock_quantity 
        INTO current_stock
        FROM inventory
        WHERE product_id = NEW.product_id;
        
        -- Nếu không đủ báo lỗi SQLSTATE '45000'.
	IF current_stock < NEW.quantity THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Số lượng sản phẩm trong kho không đủ đáp ứng đơn hàng';
	END IF;
END //
DELIMITER ;

-- B: Tạo Trigger cập nhật total_amount trong bảng orders sau khi thêm một sản phẩm mới vào order_items.
DELIMITER //
CREATE TRIGGER total_amount
AFTER INSERT ON order_items
FOR EACH ROW
BEGIN 
        UPDATE orders
        SET total_amount = total_amount + (NEW.quantity * NEW.price)
        WHERE order_id = NEW.order_id;
END //
DELIMITER ;


-- C: Tạo Trigger kiểm tra số lượng tồn kho trước khi cập nhật số lượng sản phẩm trong order_items. Nếu không đủ, báo lỗi SQLSTATE '45000'.
DELIMITER //
CREATE TRIGGER trg_check_inventory_before_update
BEFORE UPDATE ON order_items
FOR EACH ROW
BEGIN 
          DECLARE current_stock INT;
          
          -- Chỉ kiểm tra khi số lượng thay đổi
  IF NEW.quantity <> OLD.quantity THEN
          
          -- Lấy tồn kho hiện tại
        SELECT stock_quantity
        INTO current_stock
        FROM inventory
        WHERE product_id = NEW.product_id;
        
        
        -- Kiểm tra tồn kho sau khi hoàn lại số lượng cũ
        IF current_stock + OLD.quantity < NEW.quantity THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Không đủ số lượng tồn kho để cập nhật đơn hàng';
        END IF;
  END IF;
END //
DELIMITER ;

-- D:Tạo Trigger cập nhật lại total_amount trong bảng orders khi số lượng hoặc giá của một sản phẩm trong order_items thay đổi.
DELIMITER //
CREATE TRIGGER trg_update_order_total_after_update
AFTER UPDATE ON order_items
FOR EACH ROW
BEGIN  
         DECLARE amount_diff DECIMAL(10,2);
		 
        -- Chỉ xử lý khi quantity hoặc price thay đổi
	    IF NEW.quantity <> OLD.quantity 
        OR NEW.price <> OLD.price THEN  
        
        -- Tính chênh lệch tiền
        SET amount_diff =
            (NEW.quantity * NEW.price)
          - (OLD.quantity * OLD.price);
          
		-- Cập nhật total_amount của đơn hàng
          UPDATE orders
        SET total_amount = total_amount + amount_diff
        WHERE order_id = NEW.order_id;
        
	END IF;
END // 
DELIMITER ;

-- Tạo Trigger ngăn chặn việc xóa một đơn hàng có trạng thái Completed trong bảng orders. Nếu cố gắng xóa, báo lỗi SQLSTATE '45000'.
DELIMITER $$

CREATE TRIGGER trg_prevent_delete_completed_order
BEFORE DELETE ON orders
FOR EACH ROW
BEGIN
    -- Không cho phép xóa đơn hàng đã hoàn thành
    IF OLD.status = 'Completed' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Không thể xóa đơn hàng đã hoàn thành';
    END IF;
END$$

DELIMITER ;

-- Tạo Trigger hoàn trả số lượng sản phẩm vào kho (inventory) sau khi một sản phẩm trong order_items bị xóa.
		
DELIMITER $$

CREATE TRIGGER trg_return_inventory_after_delete
AFTER DELETE ON order_items
FOR EACH ROW
BEGIN
    UPDATE inventory
    SET stock_quantity = stock_quantity + OLD.quantity
    WHERE product_id = OLD.product_id;
END$$

DELIMITER ;
          

-- XÓA TRIGGER
DROP TRIGGER trg_return_inventory_after_delete;


 
 


        
        

