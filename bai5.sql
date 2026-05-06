CREATE DATABASE bai5;
USE bai5;

-- 1. Cấu trúc bảng
CREATE TABLE Departments (
    dept_id INT PRIMARY KEY,
    dept_name VARCHAR(100)
);

CREATE TABLE Beds (
    bed_id VARCHAR(10) PRIMARY KEY,
    dept_id INT,
    is_available BOOLEAN DEFAULT TRUE,
    FOREIGN KEY (dept_id) REFERENCES Departments(dept_id)
);

CREATE TABLE Patients (
    patient_id INT PRIMARY KEY,
    full_name VARCHAR(100),
    current_bed_id VARCHAR(10),
    status ENUM('Active', 'Completed') DEFAULT 'Active',
    FOREIGN KEY (current_bed_id) REFERENCES Beds(bed_id)
);

-- Dữ liệu mẫu
INSERT INTO Departments 
VALUES 
	(1, 'Cardiology'), (2, 'Neurology');
INSERT INTO Beds 
VALUES 
	('B01', 1, FALSE), ('B02', 2, TRUE), ('B03', 2, FALSE);
INSERT INTO Patients 
VALUES 
	(101, 'Nguyen Van A', 'B01', 'Active'), (102, 'Tran Thi B', NULL, 'Completed');

-- 2. Procedure Phụ: Dò tìm giường trống
DELIMITER //
CREATE PROCEDURE FindAvailableBed(
    IN p_dept_id INT, 
    OUT p_bed_id VARCHAR(10)
)
BEGIN
    -- Tìm giường đầu tiên còn trống trong khoa
    SELECT bed_id INTO p_bed_id 
    FROM Beds 
    WHERE dept_id = p_dept_id AND is_available = TRUE 
    LIMIT 1;
END //

-- 3. Procedure Master: Điều phối chuyển khoa
CREATE PROCEDURE TransferPatient(
    IN p_patient_id INT, 
    IN p_target_dept_id INT
)
BEGIN
    DECLARE v_current_bed VARCHAR(10);
    DECLARE v_new_bed VARCHAR(10);
    DECLARE v_status VARCHAR(20);
    DECLARE v_dept_name VARCHAR(100);

    -- Chốt 1: Kiểm tra trạng thái bệnh nhân
    SELECT status, current_bed_id INTO v_status, v_current_bed 
    FROM Patients WHERE patient_id = p_patient_id;

    IF v_status = 'Completed' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: Patient has already been discharged.';
    END IF;

    -- Chốt 2: Gọi Procedure phụ tìm giường
    CALL FindAvailableBed(p_target_dept_id, v_new_bed);

    -- Chốt 3: Bẫy Overbooking
    IF v_new_bed IS NULL THEN
        SELECT dept_name INTO v_dept_name FROM Departments WHERE dept_id = p_target_dept_id;
        SET @error_msg = CONCAT('Từ chối: Khoa ', v_dept_name, ' đã hết giường');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = @error_msg;
    END IF;

    -- Thực thi giao dịch an toàn
    START TRANSACTION;
        -- Giải phóng giường cũ
        IF v_current_bed IS NOT NULL THEN
            UPDATE Beds SET is_available = TRUE WHERE bed_id = v_current_bed;
        END IF;
        
        -- Khóa giường mới
        UPDATE Beds SET is_available = FALSE WHERE bed_id = v_new_bed;
        
        -- Cập nhật bệnh nhân
        UPDATE Patients SET current_bed_id = v_new_bed WHERE patient_id = p_patient_id;
    COMMIT;

    SELECT v_new_bed AS 'New_Bed_Assigned', 'Transfer Successful' AS 'Status';
END //
DELIMITER ;

-- 4. Kịch bản kiểm thử

-- Kịch bản 1: Chuyển khoa thành công
CALL TransferPatient(101, 2);

-- Kịch bản 2: Bẫy hết giường trống (Chuyển vào Khoa 1 đã hết giường)
-- CALL TransferPatient(101, 1);

-- Kịch bản 3: Bẫy bệnh nhân đã xuất viện
-- CALL TransferPatient(102, 2);

-- Kịch bản 4: Chuyển vào Khoa không tồn tại
-- CALL TransferPatient(101, 999);