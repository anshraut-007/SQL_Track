create database arko;

CREATE TABLE Departments (
    DeptID INT PRIMARY KEY,
    DeptName VARCHAR(50) NOT NULL
);

INSERT INTO Departments Values 
(101, 'DNA'),
(102, 'Enterprise Automation');

select DeptID from Departments;