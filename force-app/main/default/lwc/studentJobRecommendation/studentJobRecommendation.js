import { LightningElement, api, track } from 'lwc';
import generateJobMatches from '@salesforce/apex/JobRecommendationService.generateJobMatches';

const COLUMNS = [
    { label: 'Job Opportunity', fieldName: 'jobName', type: 'text' },
    { label: 'Match Score', fieldName: 'Match_Score__c', type: 'number' },
    { label: 'Match Status', fieldName: 'Match_Status__c', type: 'text' },
    { label: 'Recommendation', fieldName: 'recommendationText', type: 'text' },
    { label: 'Skill Match Details', fieldName: 'Skill_Match_Details__c', type: 'text' },
    { label: 'Remarks', fieldName: 'Remarks__c', type: 'text' }
];

export default class StudentJobRecommendation extends LightningElement {
    @api recordId;
    @track matches = [];
    @track errorMessage = '';
    isLoading = false;
    columns = COLUMNS;

    get showNoData() {
        return !this.isLoading && this.matches.length === 0 && !this.errorMessage;
    }

    handleFindJobs() {
        this.isLoading = true;
        this.errorMessage = '';
        this.matches = [];

        generateJobMatches({ studentId: this.recordId })
            .then(result => {
                this.matches = result.map(item => {
                    return {
                        ...item,
                        jobName: item.Job_Opportunity__r ? item.Job_Opportunity__r.Name : '',
                        recommendationText: item.Final_Recommendation__c ? 'Yes' : 'No'
                    };
                });
            })
            .catch(error => {
                this.errorMessage =
                    error?.body?.message || 'Error while fetching job recommendations.';
            })
            .finally(() => {
                this.isLoading = false;
            });
    }
}