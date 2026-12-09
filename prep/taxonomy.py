"""Lookup tables used by the cleaning pipeline: role families, skills, metros."""
import re

# ---- Role family: first matching rule on the job title wins -------------------
ROLE_RULES = [
    ("Nursing", r"\b(rn|registered nurse|nurse|lpn|cna|np)\b|nursing"),
    ("Healthcare (other)", r"physician|therapist|pharmac|medical assistant|technologist|clinical|patient|dental|caregiver|surgical|radiolog|phlebotom"),
    ("Data Science & ML", r"data scien|machine learning|\bml\b|\bai\b|artificial intelligence|deep learning|nlp|computer vision|research scientist|llm"),
    ("Data Engineering", r"data engineer|analytics engineer|etl|data architect|data platform|big data"),
    ("Data & BI Analysis", r"data analy|business intelligence|\bbi\b|analytics|reporting analyst|insights analyst|business analyst"),
    ("DevOps & Cloud", r"devops|site reliability|\bsre\b|cloud engineer|platform engineer|infrastructure engineer|kubernetes|systems engineer"),
    ("Security", r"security|cyber|infosec|penetration|soc analyst"),
    ("QA & Test", r"\bqa\b|quality assurance|test engineer|sdet|automation tester|tester"),
    ("Mobile Development", r"\bios\b|android|mobile (developer|engineer)|flutter|react native"),
    ("Frontend Engineering", r"front[ -]?end|ui engineer|web developer"),
    ("Backend Engineering", r"back[ -]?end|api engineer"),
    ("Full-Stack Engineering", r"full[ -]?stack"),
    ("Software Engineering", r"software|developer|programmer|\bswe\b|engineer,? (software|application)|founding engineer|member of technical staff"),
    ("Solutions & Sales Engineering", r"solutions? (engineer|architect|consultant)|sales engineer|pre-?sales|customer engineer"),
    ("Electrical Engineering", r"electrical|electronics|hardware engineer|power engineer|controls engineer|firmware"),
    ("Engineering (other)", r"mechanical|civil|structural|manufacturing engineer|process engineer|chemical engineer|engineer"),
    ("Product Management", r"product (manager|owner|lead|director)|\bpm\b|head of product|vp,? product"),
    ("Program & Project Management", r"program manager|project manager|\btpm\b|pmo|scrum master|delivery manager"),
    ("UX & Design", r"\bux\b|\bui\b|designer|user experience|design"),
    ("Marketing", r"marketing|brand|seo|content|social media|growth|communications|public relations"),
    ("Sales", r"sales|account (executive|manager)|business development|\bbdr\b|\bsdr\b|territory|representative"),
    ("Finance & Accounting", r"financ|accountant|accounting|audit|tax|controller|treasury|bookkeep|\bcpa\b|payroll|investment|actuar"),
    ("Human Resources", r"human resources|\bhr\b|recruit|talent|people (partner|operations)|benefits|compensation|hris"),
    ("Customer Support & Ops", r"customer (service|success|support)|support specialist|call center|help ?desk|operations"),
    ("Administrative", r"administrative|receptionist|office (manager|assistant)|executive assistant|clerk|coordinator"),
]
ROLE_RULES = [(name, re.compile(rx, re.I)) for name, rx in ROLE_RULES]

# fallback when the title matches nothing: the search query that found it
QUERY_TO_ROLE = {
    "registered nurse": "Nursing", "human resources": "Human Resources", "sales representative": "Sales",
    "product manager": "Product Management", "marketing manager": "Marketing", "financial analyst": "Finance & Accounting",
    "data analyst": "Data & BI Analysis", "accountant": "Finance & Accounting", "electrical engineer": "Electrical Engineering",
    "solutions engineer": "Solutions & Sales Engineering", "technical program manager": "Program & Project Management",
    "full stack engineer": "Full-Stack Engineering", "devops engineer": "DevOps & Cloud", "founding engineer": "Software Engineering",
    "frontend engineer": "Frontend Engineering", "backend engineer": "Backend Engineering", "UX designer": "UX & Design",
    "mobile developer": "Mobile Development", "QA engineer": "QA & Test", "software engineer": "Software Engineering",
    "data scientist": "Data Science & ML", "machine learning engineer": "Data Science & ML", "data engineer": "Data Engineering",
    "AI engineer": "Data Science & ML", "site reliability engineer": "DevOps & Cloud", "security engineer": "Security",
    "cloud engineer": "DevOps & Cloud", "project manager": "Program & Project Management",
    "mechanical engineer": "Engineering (other)", "chemical engineer": "Engineering (other)", "civil engineer": "Engineering (other)",
}


def role_family(title, query):
    t = title or ""
    for name, rx in ROLE_RULES:
        if rx.search(t):
            return name
    return QUERY_TO_ROLE.get(query if isinstance(query, str) else "", "Other")


# ---- Career level --------------------------------------------------------------
RX_INTERN = re.compile(r"\bintern(ship)?\b|co-?op\b", re.I)
RX_EXEC = re.compile(r"\b(director|vp|vice president|head of|chief|cto|cfo|ceo|coo|cio|cmo|svp|evp|partner)\b", re.I)
RX_SENIOR = re.compile(r"\b(senior|sr\.?|lead|principal|staff|distinguished|architect|iii|iv|v)\b|\bmanager\b", re.I)
RX_ENTRY = re.compile(r"\b(junior|jr\.?|entry|new grad|graduate|trainee|apprentice|i)\b|early career|level 1", re.I)

LEVEL_FROM_LINKEDIN = {
    "internship": "Intern", "entry level": "Entry", "associate": "Entry",
    "mid-senior level": "Mid", "director": "Executive", "executive": "Executive",
}


def career_level(title, li_level):
    t = title or ""
    if RX_INTERN.search(t):
        return "Intern"
    if RX_EXEC.search(t):
        return "Executive"
    if RX_SENIOR.search(t):
        return "Senior"
    if RX_ENTRY.search(t):
        return "Entry"
    return LEVEL_FROM_LINKEDIN.get(li_level.lower() if isinstance(li_level, str) else "", "Mid")


# ---- Skills dictionary: (skill, category, regex) -------------------------------------
SKILLS = [
    ("SQL", "Data", r"\bsql\b"), ("Python", "Programming", r"\bpython\b"), ("R", "Programming", r"\bR\b(?= |,|/|\)|\.)(?!&D)"),
    ("Excel", "Business Tools", r"\bexcel\b"), ("Tableau", "Data", r"\btableau\b"), ("Power BI", "Data", r"\bpower ?bi\b"),
    ("Looker", "Data", r"\blooker\b"), ("Snowflake", "Data", r"\bsnowflake\b"), ("Databricks", "Data", r"\bdatabricks\b"),
    ("Spark", "Data", r"\b(apache )?spark\b|pyspark"), ("Hadoop", "Data", r"\bhadoop\b"), ("Kafka", "Data", r"\bkafka\b"),
    ("Airflow", "Data", r"\bairflow\b"), ("dbt", "Data", r"\bdbt\b"), ("PostgreSQL", "Data", r"\bpostgres(ql)?\b"),
    ("MySQL", "Data", r"\bmysql\b"), ("MongoDB", "Data", r"\bmongo(db)?\b"), ("Statistics", "Data", r"\bstatistic(s|al)\b"),
    ("Machine Learning", "AI/ML", r"machine learning"), ("Deep Learning", "AI/ML", r"deep learning"),
    ("PyTorch", "AI/ML", r"\bpytorch\b"), ("TensorFlow", "AI/ML", r"\btensorflow\b"), ("LLMs", "AI/ML", r"\bllms?\b|large language model"),
    ("Generative AI", "AI/ML", r"generative ai|\bgenai\b|gen ai"), ("NLP", "AI/ML", r"\bnlp\b|natural language processing"),
    ("Java", "Programming", r"\bjava\b(?!script)"), ("JavaScript", "Programming", r"\bjavascript\b"),
    ("TypeScript", "Programming", r"\btypescript\b"), ("C++", "Programming", r"c\+\+"), ("C#", "Programming", r"c#|\.net\b"),
    ("Go", "Programming", r"\bgolang\b|\bgo\b(?= ?(lang|,|/))"), ("Rust", "Programming", r"\brust\b"), ("Scala", "Programming", r"\bscala\b"),
    ("Kotlin", "Programming", r"\bkotlin\b"), ("Swift", "Programming", r"\bswift\b"), ("Ruby", "Programming", r"\bruby\b|\brails\b"),
    ("PHP", "Programming", r"\bphp\b"), ("React", "Web", r"\breact(\.js|js)?\b"), ("Angular", "Web", r"\bangular\b"),
    ("Node.js", "Web", r"\bnode(\.js|js)?\b"), ("HTML/CSS", "Web", r"\bhtml\b|\bcss\b"), ("GraphQL", "Web", r"\bgraphql\b"),
    ("REST APIs", "Web", r"\brest(ful)? ?apis?\b"), ("AWS", "Cloud", r"\baws\b|amazon web services"), ("Azure", "Cloud", r"\bazure\b"),
    ("GCP", "Cloud", r"\bgcp\b|google cloud"), ("Docker", "Cloud", r"\bdocker\b"), ("Kubernetes", "Cloud", r"\bkubernetes\b|\bk8s\b"),
    ("Terraform", "Cloud", r"\bterraform\b"), ("Linux", "Cloud", r"\blinux\b"), ("CI/CD", "Cloud", r"ci/cd|continuous integration"),
    ("Git", "Programming", r"\bgit(hub|lab)?\b"), ("Agile", "Methods", r"\bagile\b|\bscrum\b"), ("Jira", "Business Tools", r"\bjira\b"),
    ("Figma", "Design", r"\bfigma\b"), ("Adobe Creative Suite", "Design", r"adobe|photoshop|illustrator"),
    ("Salesforce", "Business Tools", r"\bsalesforce\b"), ("HubSpot", "Business Tools", r"\bhubspot\b"), ("CRM", "Business Tools", r"\bcrm\b"),
    ("SAP", "Business Tools", r"\bsap\b"), ("Workday", "Business Tools", r"\bworkday\b"), ("QuickBooks", "Business Tools", r"quickbooks"),
    ("Financial Modeling", "Finance", r"financial model"), ("GAAP", "Finance", r"\bgaap\b"), ("CPA", "Finance", r"\bcpa\b"),
    ("Forecasting", "Finance", r"forecast"), ("Budgeting", "Finance", r"\bbudget(ing)?\b"),
    ("Epic EHR", "Healthcare", r"\bepic\b|electronic (health|medical) record|\behr\b|\bemr\b"), ("BLS", "Healthcare", r"\bbls\b|basic life support"),
    ("ACLS", "Healthcare", r"\bacls\b"), ("RN License", "Healthcare", r"rn licen|registered nurse licen|licensed as a registered nurse"),
    ("Patient Care", "Healthcare", r"patient care"), ("HIPAA", "Healthcare", r"\bhipaa\b"),
    ("SEO", "Marketing", r"\bseo\b"), ("Google Analytics", "Marketing", r"google analytics"), ("Digital Marketing", "Marketing", r"digital marketing"),
    ("Project Management", "Methods", r"project management|\bpmp\b"), ("Six Sigma", "Methods", r"six sigma|\blean\b"),
    ("AutoCAD", "Engineering", r"autocad"), ("MATLAB", "Engineering", r"\bmatlab\b"), ("PLC", "Engineering", r"\bplcs?\b"),
    ("Cybersecurity", "Security", r"cyber ?security|\bsiem\b|\bsoc 2\b|penetration test"),
    ("Spanish", "Languages", r"\bspanish\b|bilingual"),
]
SKILL_CATEGORY = {n: cat for n, cat, _ in SKILLS}
_CASE_SENSITIVE = {"R"}
_LOWER = [(n, re.compile(rx)) for n, _, rx in SKILLS if n not in _CASE_SENSITIVE]
_CS = [(n, re.compile(rx)) for n, _, rx in SKILLS if n in _CASE_SENSITIVE]


def extract_skills(text):
    if not text:
        return []
    low = text.lower()
    found = [n for n, rx in _LOWER if rx.search(low)]
    found += [n for n, rx in _CS if rx.search(text)]
    return sorted(found)


# ---- Metros: search metro -> (state used when location is blank) ---------------------
METRO_STATE = {
    "San Francisco Bay Area": "CA", "Washington DC Metro": "DC", "Los Angeles Metro": "CA", "Dallas-Fort Worth Metro": "TX",
    "Boston Metro": "MA", "New York City Metro": "NY", "Chicago Metro": "IL", "Salt Lake City Metro": "UT", "Seattle Metro": "WA",
    "Atlanta Metro": "GA", "Austin Metro": "TX", "Houston Metro": "TX", "Denver Metro": "CO", "Phoenix Metro": "AZ",
    "Charlotte Metro": "NC", "Philadelphia Metro": "PA", "Detroit Metro": "MI", "Minneapolis-Saint Paul": "MN",
    "Raleigh-Durham-Chapel Hill": "NC", "Columbus Metro": "OH", "San Diego Metro": "CA", "Pittsburgh Metro": "PA",
    "Tampa Bay Metro": "FL", "Nashville Metro": "TN", "Portland Metro": "OR", "Miami Metro": "FL",
}

STATES = {
    "AL": "Alabama", "AK": "Alaska", "AZ": "Arizona", "AR": "Arkansas", "CA": "California", "CO": "Colorado", "CT": "Connecticut",
    "DE": "Delaware", "DC": "District of Columbia", "FL": "Florida", "GA": "Georgia", "HI": "Hawaii", "ID": "Idaho", "IL": "Illinois",
    "IN": "Indiana", "IA": "Iowa", "KS": "Kansas", "KY": "Kentucky", "LA": "Louisiana", "ME": "Maine", "MD": "Maryland",
    "MA": "Massachusetts", "MI": "Michigan", "MN": "Minnesota", "MS": "Mississippi", "MO": "Missouri", "MT": "Montana",
    "NE": "Nebraska", "NV": "Nevada", "NH": "New Hampshire", "NJ": "New Jersey", "NM": "New Mexico", "NY": "New York",
    "NC": "North Carolina", "ND": "North Dakota", "OH": "Ohio", "OK": "Oklahoma", "OR": "Oregon", "PA": "Pennsylvania",
    "RI": "Rhode Island", "SC": "South Carolina", "SD": "South Dakota", "TN": "Tennessee", "TX": "Texas", "UT": "Utah",
    "VT": "Vermont", "VA": "Virginia", "WA": "Washington", "WV": "West Virginia", "WI": "Wisconsin", "WY": "Wyoming",
}
STATE_BY_NAME = {v.lower(): k for k, v in STATES.items()}
