CREATE DATABASE ITHelpdeskDB;

USE ITHelpdeskDB;

CREATE TABLE SLAPolicies (
    PriorityLevel VARCHAR(5) PRIMARY KEY,
    MaxResponseMinutes INT NOT NULL,
    MaxResolutionMinutes INT NOT NULL,
    Description VARCHAR(100)
);

CREATE TABLE SupportAgents (
    AgentID INT IDENTITY(1,1) PRIMARY KEY,
    FullName VARCHAR(100) NOT NULL,
    Email VARCHAR(100) UNIQUE NOT NULL,
    Tier VARCHAR(20) NOT NULL,
    IsActive BIT DEFAULT 1
);

CREATE TABLE Tickets (
    TicketID INT IDENTITY(1001,1) PRIMARY KEY,
    Title VARCHAR(200) NOT NULL,
    Description VARCHAR(MAX),
    ReportedBy VARCHAR(100) NOT NULL,
    PriorityLevel VARCHAR(5) NOT NULL FOREIGN KEY REFERENCES SLAPolicies(PriorityLevel),
    Status VARCHAR(20) NOT NULL DEFAULT 'Open' CHECK (Status IN ('Open', 'In Progress', 'Resolved', 'Closed')),
    AssignedAgentID INT NULL FOREIGN KEY REFERENCES SupportAgents(AgentID),
    CreatedAt DATETIME2 NOT NULL DEFAULT GETDATE(),
    UpdatedAt DATETIME2 NOT NULL DEFAULT GETDATE(),
    ResolvedAt DATETIME2 NULL,
    ResolutionMinutes AS DATEDIFF(MINUTE, CreatedAt, ResolvedAt) PERSISTED
);

CREATE TABLE TicketHistory (
    HistoryID INT IDENTITY(1,1) PRIMARY KEY,
    TicketID INT NOT NULL FOREIGN KEY REFERENCES Tickets(TicketID),
    OldStatus VARCHAR(20) NULL,
    NewStatus VARCHAR(20) NOT NULL,
    OldPriority VARCHAR(5) NULL,
    NewPriority VARCHAR(5) NULL,
    ChangedAt DATETIME2 NOT NULL DEFAULT GETDATE(),
    Notes VARCHAR(255)
);

CREATE TRIGGER trg_TicketCreated
ON Tickets
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO TicketHistory (TicketID, OldStatus, NewStatus, OldPriority, NewPriority, ChangedAt, Notes)
    SELECT 
        i.TicketID,
        NULL,
        i.Status,
        NULL,
        i.PriorityLevel,
        i.CreatedAt,
        'Ticket generated in system'
    FROM INSERTED i;
END;

CREATE TRIGGER trg_TicketStatusAudit
ON Tickets
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF UPDATE(Status) OR UPDATE(PriorityLevel)
    BEGIN
        INSERT INTO TicketHistory (TicketID, OldStatus, NewStatus, OldPriority, NewPriority, ChangedAt, Notes)
        SELECT 
            i.TicketID,
            d.Status,
            i.Status,
            d.PriorityLevel,
            i.PriorityLevel,
            GETDATE(),
            CASE 
                WHEN d.Status <> i.Status AND d.PriorityLevel <> i.PriorityLevel THEN 'Status and Priority updated'
                WHEN d.Status <> i.Status THEN 'Status transitioned'
                ELSE 'Priority escalated'
            END
        FROM INSERTED i
        INNER JOIN DELETED d ON i.TicketID = d.TicketID
        WHERE d.Status <> i.Status OR d.PriorityLevel <> i.PriorityLevel;
    END
END;


CREATE PROCEDURE sp_CreateTicket
    @Title VARCHAR(200),
    @Description VARCHAR(MAX),
    @ReportedBy VARCHAR(100),
    @PriorityLevel VARCHAR(5)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @SelectedAgentID INT;

    SELECT TOP 1 @SelectedAgentID = a.AgentID
    FROM SupportAgents a
    LEFT JOIN Tickets t ON a.AgentID = t.AssignedAgentID AND t.Status IN ('Open', 'In Progress')
    WHERE a.IsActive = 1
    GROUP BY a.AgentID
    ORDER BY COUNT(t.TicketID) ASC, a.AgentID ASC;

    INSERT INTO Tickets (Title, Description, ReportedBy, PriorityLevel, Status, AssignedAgentID, CreatedAt, UpdatedAt)
    VALUES (@Title, @Description, @ReportedBy, @PriorityLevel, 'Open', @SelectedAgentID, GETDATE(), GETDATE());

    SELECT 
        t.TicketID,
        t.Title,
        t.PriorityLevel,
        t.Status,
        a.FullName AS AssignedEngineer,
        s.MaxResolutionMinutes AS SLATargetMinutes,
        DATEADD(MINUTE, s.MaxResolutionMinutes, t.CreatedAt) AS SLADeadline
    FROM Tickets t
    LEFT JOIN SupportAgents a ON t.AssignedAgentID = a.AgentID
    INNER JOIN SLAPolicies s ON t.PriorityLevel = s.PriorityLevel
    WHERE t.TicketID = SCOPE_IDENTITY();
END;



CREATE PROCEDURE sp_UpdateTicketStatus
    @TicketID INT,
    @NewStatus VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE Tickets
    SET 
        Status = @NewStatus,
        UpdatedAt = GETDATE(),
        ResolvedAt = CASE WHEN @NewStatus = 'Resolved' THEN GETDATE() ELSE ResolvedAt END
    WHERE TicketID = @TicketID;
END;


CREATE PROCEDURE sp_AutoEscalateOverdueTickets
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE t
    SET 
        t.PriorityLevel = CASE 
            WHEN t.PriorityLevel = 'P3' THEN 'P2'
            WHEN t.PriorityLevel = 'P2' THEN 'P1'
            ELSE 'P1'
        END,
        t.UpdatedAt = GETDATE()
    FROM Tickets t
    INNER JOIN SLAPolicies s ON t.PriorityLevel = s.PriorityLevel
    WHERE t.Status IN ('Open', 'In Progress')
      AND t.PriorityLevel IN ('P2', 'P3')
      AND DATEDIFF(MINUTE, t.CreatedAt, GETDATE()) > s.MaxResolutionMinutes;

    SELECT @@ROWCOUNT AS TicketsEscalated;
END;


INSERT INTO SLAPolicies (PriorityLevel, MaxResponseMinutes, MaxResolutionMinutes, Description)
VALUES 
('P1', 15, 120, 'Critical - Production Outage / System Down'),
('P2', 60, 480, 'High - Major Feature Impaired'),
('P3', 240, 1440, 'Normal - General Request / Minor Bug');


INSERT INTO SupportAgents (FullName, Email, Tier)
VALUES 
('Aarav Sharma', 'aarav.sharma@enterprise.local', 'L3 Senior'),
('Priya Nair', 'priya.nair@enterprise.local', 'L2 Specialist'),
('Rohan Verma', 'rohan.verma@enterprise.local', 'L1 Support');


INSERT INTO Tickets (Title, Description, ReportedBy, PriorityLevel, Status, AssignedAgentID, CreatedAt, UpdatedAt, ResolvedAt)
VALUES
('Payment Gateway Timeout', 'Checkout API returning 504 errors', 'finance@enterprise.local', 'P1', 'Resolved', 1, DATEADD(MINUTE, -300, GETDATE()), DATEADD(MINUTE, -210, GETDATE()), DATEADD(MINUTE, -210, GETDATE())),
('VPN Connection Drops', 'Remote staff disconnected every 10 mins', 'hr@enterprise.local', 'P1', 'Resolved', 2, DATEADD(MINUTE, -400, GETDATE()), DATEADD(MINUTE, -290, GETDATE()), DATEADD(MINUTE, -290, GETDATE())),
('CRM Dashboard Slow Load', 'Reports taking 40s to render', 'sales@enterprise.local', 'P2', 'Resolved', 2, DATEADD(MINUTE, -600, GETDATE()), DATEADD(MINUTE, -420, GETDATE()), DATEADD(MINUTE, -420, GETDATE())),
('Email Sync Delay', 'Outlook mobile sync lagging by 1 hour', 'ops@enterprise.local', 'P2', 'Resolved', 3, DATEADD(MINUTE, -800, GETDATE()), DATEADD(MINUTE, -500, GETDATE()), DATEADD(MINUTE, -500, GETDATE())),
('Database Read Replica Lag', 'Analytics DB behind by 15 mins', 'bi@enterprise.local', 'P2', 'In Progress', 1, DATEADD(MINUTE, -550, GETDATE()), DATEADD(MINUTE, -500, GETDATE()), NULL),
('Printer Driver Issue', '4th Floor printer spooler stuck', 'admin@enterprise.local', 'P3', 'Open', 3, DATEADD(MINUTE, -1600, GETDATE()), DATEADD(MINUTE, -1600, GETDATE()), NULL);


INSERT INTO TicketHistory (TicketID, OldStatus, NewStatus, OldPriority, NewPriority, ChangedAt, Notes)
VALUES
(1001, 'Open', 'In Progress', 'P1', 'P1', DATEADD(MINUTE, -285, GETDATE()), 'Engineer started investigation'),
(1001, 'In Progress', 'Resolved', 'P1', 'P1', DATEADD(MINUTE, -210, GETDATE()), 'Patch deployed'),
(1002, 'Open', 'In Progress', 'P1', 'P1', DATEADD(MINUTE, -380, GETDATE()), 'Analyzing gateway logs'),
(1002, 'In Progress', 'Resolved', 'P1', 'P1', DATEADD(MINUTE, -290, GETDATE()), 'Tunnel reset');


EXEC sp_CreateTicket 
    @Title = 'SSO Login Failing for New Hires', 
    @Description = 'Azure AD SAML assertion error on portal login', 
    @ReportedBy = 'onboarding@enterprise.local', 
    @PriorityLevel = 'P1';

EXEC sp_AutoEscalateOverdueTickets;


CREATE VIEW vw_AgentPerformanceLeaderboard AS
SELECT 
    t.PriorityLevel,
    a.FullName AS AgentName,
    a.Tier,
    COUNT(t.TicketID) AS TicketsResolved,
    AVG(CAST(t.ResolutionMinutes AS DECIMAL(10,2))) AS AvgResolutionMinutes,
    DENSE_RANK() OVER (
        PARTITION BY t.PriorityLevel 
        ORDER BY AVG(CAST(t.ResolutionMinutes AS DECIMAL(10,2))) ASC
    ) AS SpeedRank
FROM Tickets t
INNER JOIN SupportAgents a ON t.AssignedAgentID = a.AgentID
WHERE t.Status = 'Resolved' AND t.ResolutionMinutes IS NOT NULL
GROUP BY t.PriorityLevel, a.FullName, a.Tier;


CREATE VIEW vw_TicketStatusDwellTime AS
SELECT 
    TicketID,
    OldStatus,
    NewStatus AS CurrentStatus,
    ChangedAt AS EnteredStatusAt,
    LAG(ChangedAt) OVER (PARTITION BY TicketID ORDER BY ChangedAt ASC) AS PreviousEventAt,
    DATEDIFF(
        MINUTE, 
        LAG(ChangedAt) OVER (PARTITION BY TicketID ORDER BY ChangedAt ASC), 
        ChangedAt
    ) AS MinutesSpentInPreviousStage,
    Notes
FROM TicketHistory;



CREATE VIEW vw_SLAComplianceMaster AS
SELECT 
    t.TicketID,
    t.Title,
    t.PriorityLevel,
    t.Status,
    a.FullName AS AssignedAgent,
    t.CreatedAt,
    t.ResolvedAt,
    s.MaxResolutionMinutes AS AllowedSLAMinutes,
    COALESCE(t.ResolutionMinutes, DATEDIFF(MINUTE, t.CreatedAt, GETDATE())) AS ElapsedMinutes,
    CASE 
        WHEN COALESCE(t.ResolutionMinutes, DATEDIFF(MINUTE, t.CreatedAt, GETDATE())) > s.MaxResolutionMinutes 
        THEN 'Breached' 
        ELSE 'Within SLA' 
    END AS SLAStatus
FROM Tickets t
LEFT JOIN SupportAgents a ON t.AssignedAgentID = a.AgentID
INNER JOIN SLAPolicies s ON t.PriorityLevel = s.PriorityLevel;


SELECT * FROM vw_AgentPerformanceLeaderboard ORDER BY PriorityLevel, SpeedRank;
SELECT * FROM vw_TicketStatusDwellTime ORDER BY TicketID, EnteredStatusAt;
SELECT * FROM vw_SLAComplianceMaster ORDER BY TicketID;


-- Step A: Generate the new ticket
EXEC sp_CreateTicket 
    @Title = 'Wi-Fi Not Connecting on 3rd Floor', 
    @Description = 'Laptop unable to obtain IP address', 
    @ReportedBy = 'user@enterprise.local', 
    @PriorityLevel = 'P2';


-- Step B: Show all tickets in the table (newest first)
SELECT * FROM Tickets ORDER BY TicketID DESC;


-- 1. Mark Ticket 1008 as Resolved (completed)
EXEC sp_UpdateTicketStatus @TicketID = 1008, @NewStatus = 'Resolved';
SELECT * FROM Tickets WHERE TicketID = 1008;


-- Check current status, assigned engineer, and SLA status
SELECT * FROM vw_SLAComplianceMaster WHERE TicketID = 1007;

-- Check full step-by-step history (when it was created, updated, or escalated)
SELECT * FROM TicketHistory WHERE TicketID = 1007 ORDER BY ChangedAt ASC;