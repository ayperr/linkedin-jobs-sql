// Controlled vocabularies: they match the values in core.postings / analytics.v_postings.

export const LEVELS = ["Internship", "Entry level", "Associate", "Mid-Senior level", "Director", "Executive", "Unknown"] as const;
export type Level = (typeof LEVELS)[number];

export const WORK_TYPES = ["Full-time", "Part-time", "Contract", "Temporary", "Internship", "Volunteer", "Other"] as const;
export const APPLICATION_TYPES = ["SimpleOnsiteApply", "ComplexOnsiteApply", "OffsiteApply"] as const;
export const APPLICATION_LABEL: Record<string, string> = {
  SimpleOnsiteApply: "LinkedIn Easy Apply", ComplexOnsiteApply: "LinkedIn apply (with questions)",
  OffsiteApply: "Company website", UnknownApply: "Unknown",
};

export const ROLE_FAMILIES = [
  "Administrative", "Customer Service & Operations", "Data & BI Analysis", "Data Engineering", "Data Science & ML",
  "Design & Creative", "DevOps & Cloud", "Education", "Engineering", "Finance & Accounting", "Healthcare (other)",
  "Human Resources", "Legal", "Management", "Manufacturing & Production", "Marketing & Communications", "Nursing",
  "Other", "Product & Project Management", "QA & Test", "Retail & Hospitality", "Sales & Business Development",
  "Security", "Skilled Trades & Maintenance", "Software Engineering", "Transportation & Logistics",
] as const;

export const STATES: Record<string, string> = {
  AL: "Alabama", AK: "Alaska", AZ: "Arizona", AR: "Arkansas", CA: "California", CO: "Colorado", CT: "Connecticut",
  DE: "Delaware", DC: "District of Columbia", FL: "Florida", GA: "Georgia", HI: "Hawaii", ID: "Idaho", IL: "Illinois",
  IN: "Indiana", IA: "Iowa", KS: "Kansas", KY: "Kentucky", LA: "Louisiana", ME: "Maine", MD: "Maryland",
  MA: "Massachusetts", MI: "Michigan", MN: "Minnesota", MS: "Mississippi", MO: "Missouri", MT: "Montana",
  NE: "Nebraska", NV: "Nevada", NH: "New Hampshire", NJ: "New Jersey", NM: "New Mexico", NY: "New York",
  NC: "North Carolina", ND: "North Dakota", OH: "Ohio", OK: "Oklahoma", OR: "Oregon", PA: "Pennsylvania",
  RI: "Rhode Island", SC: "South Carolina", SD: "South Dakota", TN: "Tennessee", TX: "Texas", UT: "Utah",
  VT: "Vermont", VA: "Virginia", WA: "Washington", WV: "West Virginia", WI: "Wisconsin", WY: "Wyoming", PR: "Puerto Rico",
};

// place phrases -> state
export const PLACE_ALIASES: [string, string][] = [
  ["bay area", "CA"], ["silicon valley", "CA"], ["san francisco", "CA"], ["los angeles", "CA"], ["san diego", "CA"],
  ["nyc", "NY"], ["new york city", "NY"], ["manhattan", "NY"], ["brooklyn", "NY"], ["dfw", "TX"], ["dallas", "TX"],
  ["houston", "TX"], ["austin", "TX"], ["chicago", "IL"], ["seattle", "WA"], ["boston", "MA"], ["atlanta", "GA"],
  ["miami", "FL"], ["denver", "CO"], ["phoenix", "AZ"], ["philadelphia", "PA"], ["washington dc", "DC"], ["d.c.", "DC"],
  ["washington state", "WA"], ["detroit", "MI"], ["minneapolis", "MN"], ["charlotte", "NC"], ["nashville", "TN"],
];

// phrases -> role families (longest first when matching)
export const ROLE_ALIASES: [string, string[]][] = [
  ["software engineer", ["Software Engineering"]], ["software developer", ["Software Engineering"]], ["developer", ["Software Engineering"]],
  ["software", ["Software Engineering"]], ["programmer", ["Software Engineering"]], ["swe", ["Software Engineering"]],
  ["data scientist", ["Data Science & ML"]], ["data science", ["Data Science & ML"]], ["machine learning", ["Data Science & ML"]],
  ["ml engineer", ["Data Science & ML"]], ["ai engineer", ["Data Science & ML"]],
  ["data engineer", ["Data Engineering"]], ["data analyst", ["Data & BI Analysis"]], ["business analyst", ["Data & BI Analysis"]],
  ["analyst", ["Data & BI Analysis", "Finance & Accounting"]], ["analytics", ["Data & BI Analysis"]],
  ["devops", ["DevOps & Cloud"]], ["cloud", ["DevOps & Cloud"]], ["network engineer", ["DevOps & Cloud"]],
  ["security", ["Security"]], ["cybersecurity", ["Security"]], ["qa", ["QA & Test"]], ["tester", ["QA & Test"]],
  ["engineer", ["Engineering"]], ["mechanical engineer", ["Engineering"]], ["electrical engineer", ["Engineering"]],
  ["civil engineer", ["Engineering"]],
  ["registered nurse", ["Nursing"]], ["nurse", ["Nursing"]], ["nursing", ["Nursing"]], ["rn", ["Nursing"]],
  ["healthcare", ["Nursing", "Healthcare (other)"]], ["medical", ["Healthcare (other)"]], ["therapist", ["Healthcare (other)"]],
  ["pharmacist", ["Healthcare (other)"]],
  ["product manager", ["Product & Project Management"]], ["project manager", ["Product & Project Management"]],
  ["program manager", ["Product & Project Management"]],
  ["designer", ["Design & Creative"]], ["design", ["Design & Creative"]], ["ux", ["Design & Creative"]],
  ["marketing", ["Marketing & Communications"]], ["communications", ["Marketing & Communications"]],
  ["sales", ["Sales & Business Development"]], ["account executive", ["Sales & Business Development"]],
  ["business development", ["Sales & Business Development"]],
  ["accountant", ["Finance & Accounting"]], ["accounting", ["Finance & Accounting"]], ["finance", ["Finance & Accounting"]],
  ["financial", ["Finance & Accounting"]],
  ["hr", ["Human Resources"]], ["human resources", ["Human Resources"]], ["recruiter", ["Human Resources"]],
  ["lawyer", ["Legal"]], ["attorney", ["Legal"]], ["paralegal", ["Legal"]], ["legal", ["Legal"]],
  ["teacher", ["Education"]], ["education", ["Education"]], ["tutor", ["Education"]],
  ["driver", ["Transportation & Logistics"]], ["warehouse", ["Transportation & Logistics"]], ["logistics", ["Transportation & Logistics"]],
  ["technician", ["Skilled Trades & Maintenance"]], ["mechanic", ["Skilled Trades & Maintenance"]], ["maintenance", ["Skilled Trades & Maintenance"]],
  ["electrician", ["Skilled Trades & Maintenance"]],
  ["retail", ["Retail & Hospitality"]], ["cashier", ["Retail & Hospitality"]], ["restaurant", ["Retail & Hospitality"]],
  ["hospitality", ["Retail & Hospitality"]], ["cook", ["Retail & Hospitality"]],
  ["manufacturing", ["Manufacturing & Production"]], ["production", ["Manufacturing & Production"]], ["operator", ["Manufacturing & Production"]],
  ["customer service", ["Customer Service & Operations"]], ["customer support", ["Customer Service & Operations"]],
  ["operations", ["Customer Service & Operations"]],
  ["administrative", ["Administrative"]], ["assistant", ["Administrative"]], ["receptionist", ["Administrative"]],
  ["manager", ["Management"]], ["management", ["Management"]],
];

export const INDUSTRY_ALIASES: [string, string][] = [
  ["hospitals", "Hospitals and Health Care"], ["hospital", "Hospitals and Health Care"], ["health care", "Hospitals and Health Care"],
  ["staffing", "Staffing and Recruiting"], ["banking", "Banking"], ["banks", "Banking"], ["financial services", "Financial Services"],
  ["retail", "Retail"], ["software companies", "Software Development"], ["tech companies", "Software Development"],
  ["it services", "IT Services and IT Consulting"], ["consulting", "Business Consulting and Services"],
  ["insurance", "Insurance"], ["manufacturing", "Manufacturing"], ["construction", "Construction"], ["real estate", "Real Estate"],
  ["higher education", "Higher Education"], ["universities", "Higher Education"], ["government", "Government Administration"],
  ["pharma", "Pharmaceutical Manufacturing"], ["biotech", "Biotechnology Research"], ["restaurants", "Restaurants"],
];
