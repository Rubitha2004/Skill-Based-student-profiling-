public with sharing class JobRecommendationService {

    @AuraEnabled
    public static List<Job_Match__c> generateJobMatches(Id studentId) {
        
        Student__c student = [
            SELECT Id, Name, Department__c, CGPA__c, Passing_Year__c, Skills__c,
                   Status__c, Eligible_for_Placement__c, Match_Count__c
            FROM Student__c
            WHERE Id = :studentId
            LIMIT 1
        ];

        if (student.Status__c != 'Active' || student.Eligible_for_Placement__c == false) {
            return new List<Job_Match__c>();
        }

        List<Job_Match__c> oldMatches = [
            SELECT Id
            FROM Job_Match__c
            WHERE Student__c = :student.Id
        ];

        if (!oldMatches.isEmpty()) {
            delete oldMatches;
        }

        List<Job_Opportunity__c> jobs = [
            SELECT Id, Name, Job_Role__c, Opportunity_Type__c,
                   Required_Department__c, Required_CGPA__c, Required_Skills__c,
                   Location__c, Package__c, Last_Date__c, Status__c,
                   Min_Passing_Year__c, Active__c
            FROM Job_Opportunity__c
            WHERE Status__c = 'Open'
            AND Active__c = true
        ];

        List<Job_Match__c> matchesToInsert = new List<Job_Match__c>();

        Set<String> studentSkills = new Set<String>();
        if (student.Skills__c != null) {
            for (String skill : student.Skills__c.split(';')) {
                studentSkills.add(skill.trim().toLowerCase());
            }
        }

        for (Job_Opportunity__c job : jobs) {
            Integer score = 0;
            Boolean eligibleDepartment = false;
            Boolean eligibleCGPA = false;
            Boolean eligibleSkills = false;
            Boolean eligiblePassingYear = false;
            List<String> matchedSkills = new List<String>();

            if (student.Department__c != null && job.Required_Department__c != null &&
                student.Department__c == job.Required_Department__c) {
                score += 30;
                eligibleDepartment = true;
            }

            if (student.CGPA__c != null && job.Required_CGPA__c != null &&
                student.CGPA__c >= job.Required_CGPA__c) {
                score += 25;
                eligibleCGPA = true;
            }

            if (student.Passing_Year__c != null && job.Min_Passing_Year__c != null &&
                student.Passing_Year__c >= job.Min_Passing_Year__c) {
                score += 15;
                eligiblePassingYear = true;
            }

            if (job.Required_Skills__c != null) {
                List<String> requiredSkills = job.Required_Skills__c.split(';');
                for (String skill : requiredSkills) {
                    String normalizedSkill = skill.trim().toLowerCase();
                    if (studentSkills.contains(normalizedSkill)) {
                        matchedSkills.add(skill.trim());
                    }
                }

                if (!matchedSkills.isEmpty()) {
                    score += 30;
                    eligibleSkills = true;
                }
            }

            Boolean finalRecommendation = (score >= 70);
            String matchStatus = finalRecommendation ? 'Recommended' : 'Not Recommended';

            Job_Match__c matchRecord = new Job_Match__c();
            matchRecord.Student__c = student.Id;
            matchRecord.Job_Opportunity__c = job.Id;
            matchRecord.Match_Score__c = score;
            matchRecord.Match_Status__c = matchStatus;
            matchRecord.Matched_On__c = System.now();
            matchRecord.Eligible_Department__c = eligibleDepartment;
            matchRecord.Eligible_CGPA__c = eligibleCGPA;
            matchRecord.Eligible_Skills__c = eligibleSkills;
            matchRecord.Final_Recommendation__c = finalRecommendation;
            matchRecord.Skill_Match_Details__c = matchedSkills.isEmpty()
                ? 'No matching skills'
                : 'Matched Skills: ' + String.join(matchedSkills, ', ');
            matchRecord.Remarks__c = finalRecommendation
                ? 'Student is eligible for this job'
                : 'Student does not meet enough criteria';

            matchesToInsert.add(matchRecord);
        }

        if (!matchesToInsert.isEmpty()) {
            insert matchesToInsert;
        }

        Integer recommendedCount = 0;
        for (Job_Match__c jm : matchesToInsert) {
            if (jm.Final_Recommendation__c == true) {
                recommendedCount++;
            }
        }

        student.Match_Count__c = recommendedCount;
        update student;

        return [
            SELECT Id, Name, Match_Score__c, Match_Status__c, Final_Recommendation__c,
                   Skill_Match_Details__c, Remarks__c, Job_Opportunity__c,
                   Job_Opportunity__r.Name
            FROM Job_Match__c
            WHERE Student__c = :student.Id
            ORDER BY CreatedDate DESC
        ];
    }
}