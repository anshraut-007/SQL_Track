Create Database IT_Helpdesk;

USE IT_Helpdesk;

Create Table Agents (
  AgentID INT Identity(1,1) Primary Key,
  AgentName Varchar(50) NOT NULL
);


Create Table Tickets (
 TicketID INT Identity(101,1) Primary Key,
 IssueTitle Varchar(50) NOT NULL,
 Priority_write Varchar(5) NOT NULL Check (Priority_write in ('P1', 'P2', 'P3')),
 Status VARCHAR(20) NOT NULL DEFAULT 'Open',
 AgentID INT FOREIGN KEY REFERENCES Agents(AgentID),
 CreatedAt DATETIME DEFAULT GETDATE(), 
 ResolvedAt DATETIME NULL,
 ResolutionMinutes AS DATEDIFF(MINUTE, CreatedAt, ResolvedAt)
);


INSERT INTO Agents (AgentName)
VALUES ('Mukesh'), 
('Ramesh'),
('Arnav'),
('Umesh');

INSERT INTO Tickets (IssueTitle,Priority_write,AgentID) 
VALUES ('Wifi Not Working', 'P1', 1),
('Battery Issue in laptop', 'P2', 2),
('Admin access to Install something', 'P3', 3),
('Slow Internet in laptop', 'P2', 2);


select * from Tickets;
select * from Agents;

Update Tickets 
SET Status = 'Resolved', ResolvedAt = GetDate()
Where TicketID = 102;


Select 
t.TicketID,
t.IssueTitle,
t.Priority_write,
t.Status,
t.AgentID,
t.CreatedAt,
t.ResolvedAt,
t.ResolutionMinutes,

CASE
 --When t.Status <> 'Resolved' Then 'Pending'
 When t.Priority_write = 'P1' AND Coalesce(t.ResolutionMinutes,DATEDIFF(MINUTE, t.CreatedAt, GetDate())) > 60 Then 'SLA Breached'
 When t.Priority_write = 'P2' AND Coalesce(t.ResolutionMinutes,DATEDIFF(Minute, t.CreatedAt, GetDate())) > 240 Then 'SLA Breached'
 When t.Priority_write = 'P3' AND coalesce(t.ResolutionMinutes,DATEDIFF(Minute, t.CreatedAt, GetDate())) > 480 Then 'SLA Breached'
 When t.Status <> 'Resolved' Then 'Pending'
Else 'Within Time Limits'

End as SLA_Information
from Tickets t
Join Agents a ON t.AgentID = a.AgentID;


Select * from tickets;


USE IT_Helpdesk;

WITH WithinTimeTickets AS (
    SELECT 
        a.AgentID,
        a.AgentName,
        COUNT(t.TicketID) AS TicketsSolvedWithinSLA,
        DENSE_RANK() OVER (ORDER BY COUNT(t.TicketID) DESC) AS RankNum
    FROM Agents a
    INNER JOIN Tickets t ON a.AgentID = t.AgentID
    WHERE t.Status = 'Resolved'
      AND (
          (t.Priority_write = 'P1' AND t.ResolutionMinutes <= 60) OR
          (t.Priority_write = 'P2' AND t.ResolutionMinutes <= 240) OR
          (t.Priority_write = 'P3' AND t.ResolutionMinutes <= 480)
      )
    GROUP BY a.AgentID, a.AgentName
)
SELECT AgentID, AgentName, TicketsSolvedWithinSLA
FROM WithinTimeTickets
WHERE RankNum = 2;