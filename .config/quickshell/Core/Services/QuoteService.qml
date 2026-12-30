import QtQuick
pragma Singleton

QtObject {
    property var categories: ["All"]
    property string currentCategory: SettingsService.quoteCategory
    property var quotes: [{
        "text": "Waste no more time arguing about what a good man should be. Be one.",
        "author": "Marcus Aurelius",
        "category": "Philosophy"
    }, {
        "text": "We suffer more often in imagination than in reality.",
        "author": "Seneca",
        "category": "Philosophy"
    }, {
        "text": "The only true wisdom is in knowing you know nothing.",
        "author": "Socrates",
        "category": "Philosophy"
    }, {
        "text": "Life is what happens when you're busy making other plans.",
        "author": "John Lennon",
        "category": "Life"
    }, {
        "text": "It is not that we have a short time to live, but that we waste a lot of it.",
        "author": "Seneca",
        "category": "Philosophy"
    }, {
        "text": "You have power over your mind - not outside events. Realize this, and you will find strength.",
        "author": "Marcus Aurelius",
        "category": "Philosophy"
    }, {
        "text": "Talk is cheap. Show me the code.",
        "author": "Linus Torvalds",
        "category": "Programming"
    }, {
        "text": "First, solve the problem. Then, write the code.",
        "author": "John Johnson",
        "category": "Programming"
    }, {
        "text": "Make it work, make it right, make it fast.",
        "author": "Kent Beck",
        "category": "Programming"
    }, {
        "text": "Programs must be written for people to read, and only incidentally for machines to execute.",
        "author": "Harold Abelson",
        "category": "Programming"
    }, {
        "text": "Code is like humor. When you have to explain it, it’s bad.",
        "author": "Cory House",
        "category": "Programming"
    }, {
        "text": "Simplicity is the soul of efficiency.",
        "author": "Austin Freeman",
        "category": "Programming"
    }, {
        "text": "There are only two hard things in Computer Science: cache invalidation and naming things.",
        "author": "Phil Karlton",
        "category": "Programming"
    }, {
        "text": "In order to understand recursion, one must first understand recursion.",
        "author": "Anonymous",
        "category": "Programming"
    }, {
        "text": "It's not a bug – it's an undocumented feature.",
        "author": "Anonymous",
        "category": "Humor"
    }, {
        "text": "The best thing about a boolean is even if you are wrong, you are only off by a bit.",
        "author": "Anonymous",
        "category": "Humor"
    }, {
        "text": "Complexity is your enemy. Any fool can make something complicated.",
        "author": "Tony Hoare",
        "category": "Programming"
    }, {
        "text": "Before software can be reusable it first has to be usable.",
        "author": "Ralph Johnson",
        "category": "Programming"
    }, {
        "text": "Premature optimization is the root of all evil.",
        "author": "Donald Knuth",
        "category": "Programming"
    }, {
        "text": "The function of good software is to make the invisible visible.",
        "author": "Steve McConnell",
        "category": "Programming"
    }, {
        "text": "Any fool can write code that a computer can understand. Good programmers write code that humans can understand.",
        "author": "Martin Fowler",
        "category": "Programming"
    }, {
        "text": "Truth can only be found in one place: the code.",
        "author": "Robert C. Martin",
        "category": "Programming"
    }, {
        "text": "Happiness is not an ideal of reason, but of imagination.",
        "author": "Immanuel Kant",
        "category": "Philosophy"
    }, {
        "text": "We are what we repeatedly do. Excellence, then, is not an act, but a habit.",
        "author": "Aristotle",
        "category": "Philosophy"
    }, {
        "text": "A computer once beat me at chess, but it was no match for me at kick boxing.",
        "author": "Emo Philips",
        "category": "Humor"
    }, {
        "text": "Youth is happy because it has the capacity to see beauty. Anyone who keeps the ability to see beauty never grows old.",
        "author": "Franz Kafka",
        "category": "Life"
    }, {
        "text": "By believing passionately in something that still does not exist, we create it.",
        "author": "Franz Kafka",
        "category": "Philosophy"
    }, {
        "text": "He who has a why to live for can bear almost any how.",
        "author": "Friedrich Nietzsche",
        "category": "Philosophy"
    }, {
        "text": "And those who were seen dancing were thought to be insane by those who could not hear the music.",
        "author": "Friedrich Nietzsche",
        "category": "Philosophy"
    }, {
        "text": "My grief counselor died. He was so good, I don’t even care.",
        "author": "Gary Delaney",
        "category": "Humor"
    }, {
        "text": "Even people who are good for nothing have the capacity to bring a smile to your face, for instance when you push them down the stairs.",
        "author": "Anonymous",
        "category": "Humor"
    }, {
        "text": "I’ll never forget my Granddad’s last words to me just before he died. 'Are you still holding the ladder?'",
        "author": "Anonymous",
        "category": "Humor"
    }, {
        "text": "I was playing chess with my friend and he said, 'Let's make this interesting'. So we stopped playing chess.",
        "author": "Matt Kirshen",
        "category": "Humor"
    }]
    property var currentQuote
    property int _lastDeadpanIndex: -1
    property string _lastContextualLine: ""
    readonly property var deadpanLines: [
        "Your RAM is fine. Mostly.",
        "I pushed the mug. Gravity did the rest.",
        "Another terminal. Bold choice.",
        "Zero warnings. Suspicious.",
        "Tabs, spaces — I nap on the keyboard either way.",
        "Compiling excuses...",
        "Uptime is just a high score.",
        "Have you tried closing 40 browser tabs?",
        "Everything is under control. Probably.",
        "I would help, but I am 24 pixels tall.",
        "Memory leak or emotional attachment to Zen?",
        "Purring at 60 FPS.",
        "Workspaces are tidy. My fur is not.",
        "Please stop clicking me. Or keep going."
    ]
    readonly property var kuroDeadpanLines: [
        "Void cat reporting: zero bugs seen in the dark.",
        "Staring into your dark theme. It stares back.",
        "Midnight tuxedo, formal enough for prod deploys.",
        "I knocked your daemon off the shelf. It restarted.",
        "Golden eyes see every unclosed bracket.",
        "Sleeping on the warm GPU exhaust again.",
        "Silent paws, loud opinions on your dotfiles.",
        "Your shaders are clean. Almost as sleek as my fur.",
        "Only 24 pixels of pure midnight chaos.",
        "Purring in low-latency mode.",
        "No light mode allowed while I'm on watch.",
        "Double-click for scritches. Scroll for fish."
    ]
    readonly property var catActionLines: ({
        "shiero": {
            "pet": [
                "*purrs at 120Hz*",
                "Head scritches accepted. Proceed.",
                "Brrrrp! Right behind the ears!",
                "Maximum coziness achieved.",
                "Keep petting. I'll guard your uptime."
            ],
            "play": [
                "Yarn acquired! Target locked!",
                "Zoomies protocol engaged!",
                "Pounce accuracy: 100%.",
                "Look at me bat this pixel yarn!"
            ],
            "treat": [
                "Cronch! Best fish in Wayland.",
                "Snack received. Your RAM is spared.",
                "10/10 crispy pixel salmon.",
                "More fish, fewer merge conflicts!"
            ],
            "nap": [
                "Loaf mode engaged. Wake me for snacks.",
                "Tucking paws in... zZz."
            ],
            "wake": [
                "*biig stretch* Back on desk duty!",
                "*yawn* What workspace are we on?"
            ]
        },
        "kuro": {
            "pet": [
                "*soft midnight purr* Acceptable.",
                "You may continue the chin scritches.",
                "Void affection level +1.",
                "Sleek fur, happy tuxedo cat."
            ],
            "play": [
                "Golden yarn stands no chance.",
                "Shadow pounce executed cleanly.",
                "3 AM zoomies, now available in daylight.",
                "Catching stray threads in the compositor."
            ],
            "treat": [
                "Minty fish snack. Exquisite.",
                "Bribe accepted. I shall allow this commit.",
                "Crunchy fish, smooth frames.",
                "Fine dining for a tuxedo cat."
            ],
            "nap": [
                "Melting into the dark theme... zZz.",
                "Entering stealth loaf mode."
            ],
            "wake": [
                "*elongated shadow stretch* I'm awake.",
                "*yawn* Did anything break while I napped?"
            ]
        }
    })

    function nextDeadpanLine(catVariant) {
        const pool = (catVariant === "kuro") ? kuroDeadpanLines : deadpanLines;
        if (!pool || pool.length === 0)
            return "...";
        if (pool.length === 1)
            return pool[0];
        let idx = Math.floor(Math.random() * pool.length);
        if (idx === _lastDeadpanIndex)
            idx = (idx + 1) % pool.length;
        _lastDeadpanIndex = idx;
        return pool[idx];
    }

    function nextCatInteractionLine(catVariant, action, streak) {
        const key = (catVariant === "kuro") ? "kuro" : "shiero";
        const bucket = (catActionLines[key] && catActionLines[key][action]) || [];
        if (bucket.length === 0)
            return nextDeadpanLine(key);
        const filtered = bucket.filter(function(line) { return line !== _lastContextualLine; });
        const src = filtered.length > 0 ? filtered : bucket;
        let line = src[Math.floor(Math.random() * src.length)];
        if (action === "pet" && Number(streak) >= 3)
            line += " (♥ x" + Math.round(Number(streak)) + ")";
        _lastContextualLine = line;
        return line;
    }

    function nextContextualLine(ctx) {
        const c = ctx || {};
        const catVariant = c.catVariant === "kuro" ? "kuro" : "shiero";
        const live = [];
        if (c.ram !== undefined && Number(c.ram) >= 75)
            live.push("RAM is at " + Math.round(Number(c.ram)) + "%. Cozy, or crowded?");
        else if (c.ram !== undefined && Number(c.ram) > 0)
            live.push("Only " + Math.round(Number(c.ram)) + "% RAM used. Room for snacks.");
        if (c.cpu !== undefined && Number(c.cpu) >= 75)
            live.push("CPU at " + Math.round(Number(c.cpu)) + "%. Warm paws.");
        if (c.trackTitle && String(c.trackTitle).trim() !== "")
            live.push("Vibing to " + String(c.trackTitle).trim().slice(0, 32) + ".");
        if (c.isRaining)
            live.push("Rain outside. Good day to stay indoors.");
        if (c.isLateNight)
            live.push(catVariant === "kuro" ? "Past 2 AM. Peak Kuro hours." : "Past 2 AM. Even NPCs blink slower.");
        if (c.recentArenaSec && Number(c.recentArenaSec) > 0) {
            const label = c.recentArenaLabel ? String(c.recentArenaLabel) : (Math.round(Number(c.recentArenaSec)) + "s");
            const game = c.recentArenaGame ? (" in " + String(c.recentArenaGame)) : "";
            live.push("Back from " + label + game + ". Nice run.");
        }
        if (c.pomoRunning)
            live.push("Focus sprint active. Do not tab out.");

        let choice = "";
        if (live.length > 0 && Math.random() < 0.55) {
            const pool = live.filter(function(line) { return line !== _lastContextualLine; });
            const src = pool.length > 0 ? pool : live;
            choice = src[Math.floor(Math.random() * src.length)];
        } else {
            choice = nextDeadpanLine(catVariant);
            if (choice === _lastContextualLine)
                choice = nextDeadpanLine(catVariant);
        }
        _lastContextualLine = choice;
        return choice;
    }

    function getCategories() {
        for (let i = 0; i < quotes.length; i++) {
            if (!categories.includes(quotes[i].category))
                categories.push(quotes[i].category);

        }
    }

    function generateRandomQuote() {
        let arr = [];
        for (let i = 0; i < quotes.length; i++) {
            if (currentCategory === "All" || quotes[i].category === currentCategory)
                arr.push(quotes[i]);

        }
        if (arr.length === 0)
            return ;

        if (arr.length === 1) {
            currentQuote = arr[0];
            return ;
        }
        let randomIndex = Math.floor(Math.random() * arr.length);
        let selectedQuote = arr[randomIndex];
        while (currentQuote && selectedQuote.text === currentQuote.text) {
            randomIndex = Math.floor(Math.random() * arr.length);
            selectedQuote = arr[randomIndex];
        }
        currentQuote = selectedQuote;
    }

    Component.onCompleted: {
        getCategories();
        generateRandomQuote();
    }
    onCurrentCategoryChanged: {
        generateRandomQuote();
    }
}
