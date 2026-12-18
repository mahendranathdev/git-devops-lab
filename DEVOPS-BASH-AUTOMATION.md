# Bash scripting and automation for DevOps

**Goal** • Turn a manual check into a repeatable decision that a person or a continuous integration (CI) job can use. Start with made-up HTTP responses. Finish with the issue tracker in this repository.

### Lesson 1. Run your first script

Bash is a shell. It reads commands, expands variables and runs programs. A script saves those steps in a file. Start in a Bash terminal at the root of your local git-devops-lab checkout. No root access is needed.

```bash
bash --version | head -n 1
bash -n bash-basics.sh
bash bash-basics.sh "issue api" 200 502 200
echo "$?"
```

**Predict the result.** Two requests returned 200. The middle one returned 502. The exercise treats only 200 as success, so the whole check fails. The script simulates these values without contacting any server.

```text
PASS  issue api  HTTP 200
FAIL  issue api  HTTP 502
PASS  issue api  HTTP 200
Checks: 3 | Failures: 1
1
```

The last number is the script's exit status. Print it immediately. Another command replaces it. If your terminal collects output and errors separately, the failure message may appear in a different position.

```mermaid
flowchart TD
 A["Read inputs"] --> B["Validate each code"]
 B -->|Invalid| C["Exit 2"]
 B -->|Valid| D["Count failures"]
 D -->|None| E["Exit 0"]
 D -->|Any| F["Exit 1"]
```

**What to remember** • bash -n checks syntax without running the script. It cannot verify that a server is reachable. When running a file directly as ./script.sh, the first line selects an interpreter and the file needs execute permission. Invoking bash script.sh works with a readable file. Avoid sh for examples that use Bash arrays or double brackets.

**Three evening sessions** • Start with lessons 1 to 3 and the offline script. Next, practice logging and failure handling. Finally, run the API project and answer the interview questions aloud.

## Inputs, variables and quoting

### Lesson 2. Store a value and reuse it

```bash
service="issue api"
port=8000
url="http://127.0.0.1:$port/"
printf 'Checking %s at %s\n' "$service" "$url"
printf '%s\n' '$service'
```

**Walk through it.** Assign a value with no spaces around the equals sign. Double quotes expand the variable and preserve the space in the name. Single quotes keep the text literal. The final command prints $service. The first argument to printf is a fixed format. Each %s inserts a string and the backslash-n ends the line.

### Lesson 3. Pass values into a script

| Expression | Meaning | In the offline exercise |
|---|---|---|
| $0 | Name used to invoke the script | bash-basics.sh |
| $1 | First positional argument | issue api, passed as one quoted argument |
| $# | Number of positional arguments | Four before shift and three afterward |
| "$@" | Each argument as a separate word | Preserves multi-word inputs |
| $? | Status of the previous command | Read immediately after the check |
| ${1:-issue-api} | Default if the first argument is empty or missing | Supplies a sample service name |
| ${PORT-8000} | Default only when PORT is unset | An explicitly empty port fails validation |

```bash
bash bash-basics.sh "issue api" 200 200
echo "$?"
bash bash-basics.sh "issue api" bad
echo "$?"
```

Expect 0, then 2. The second run demonstrates the input error chosen for these scripts. Exit code 2 is a convention for this project. Other programs can use it differently.

**Environment variables** • PORT=9000 bash check-api.sh supplies a value to that one invocation. An exported variable is inherited by later child processes. Keep credentials out of command history, diagnostic output and Git.

## Decisions, loops and functions

### Lesson 4. Read the complete offline script

```bash
#!/usr/bin/env bash
# Run with Bash. This drill needs no server and makes no network requests.
set -u
service=${1:-issue-api}
if (( $# > 0 )); then shift; fi
codes=("$@")
if (( ${#codes[@]} == 0 )); then codes=(200 502 200); fi

report_status() {
    local name=$1 code=$2
    if [[ $code == 200 ]]; then
        printf 'PASS  %s  HTTP %s\n' "$name" "$code"
        return 0
    fi
    printf 'FAIL  %s  HTTP %s\n' "$name" "$code" >&2
    return 1
}

failures=0
for code in "${codes[@]}"; do
    if [[ ! $code =~ ^[1-5][0-9]{2}$ ]]; then
        printf 'Invalid HTTP status: %s\n' "$code" >&2
        exit 2
    fi
    if ! report_status "$service" "$code"; then
        failures=$((failures + 1))
    fi
done
printf 'Checks: %d | Failures: %d\n' "${#codes[@]}" "$failures"
if (( failures > 0 )); then exit 1; fi
exit 0
```

**Step 1. Parse.** The first line selects Bash when executed directly. The -u option catches many references to unset variables. After saving the name, shift removes it from the argument list. The guard avoids shifting an empty list.

**Step 2. Repeat.** The array keeps codes in order. The quoted array expansion gives the loop one code per iteration. With no supplied codes, you get a deliberately failing sample. The regular expression accepts exactly three digits from 100 through 599.

**Step 3. Decide.** The function receives its own arguments. local keeps the name and code within the function. return gives a result to the caller. The ! operator reverses the success test so the counter increases only after a failure. The final exit ends the script.

**Try it** • Predict how many failures result from 204, 200 and 503. The answer is two. HTTP 204 can be valid elsewhere. This exercise requires a 200 response because the real endpoint serves a list.

## Read logs and handle failures

### Lesson 5. Separate output from diagnostics

```bash
bash bash-basics.sh demo 200 502 200 2>&1 | grep '^FAIL'
```

A pipe passes standard output to the next command. File descriptor 1 is standard output and 2 is standard error. Here 2>&1 sends both streams to grep. Use > to replace a file and >> to append. Both can change files. The example only prints to your terminal.

```bash
(
    set -o pipefail
    bash bash-basics.sh demo 200 502 200 2>&1 | grep '^FAIL'
    printf 'Pipeline status: %s\n' "$?"
)
```

Without pipefail, a successful grep can hide the first script's failure. With pipefail, the pipeline reports the rightmost nonzero status, or zero if all stages succeed. The printed value is 1. The parentheses keep this option change inside a subshell. The final printf itself normally succeeds.

### Lesson 6. Read a stream one line at a time

```bash
printf '%s\n' 'api 200' 'api 502' 'web 200' |
while read -r service status; do
    if [[ $status != 200 ]]; then
        printf 'Investigate %s, HTTP %s\n' "$service" "$status"
    fi
done
```

Expect one message for api. The read command splits each input line into fields. Use IFS= read -r line when the entire line, including leading spaces, must survive. A loop fed by a pipeline often runs in a subshell. If you need a counter afterward, feed a file into the loop with done < file instead.

### Lesson 7. Understand strict mode

**set -e** exits on many unhandled failures. It has exceptions inside conditions, including if and !. **set -u** catches many unset values. **set -o pipefail** exposes failed pipeline stages. Handle expected errors explicitly. A grep status of 1 means it found no match, which can be normal.

**Debugging** • Start with bash -n. For this synthetic exercise only, try bash -x bash-basics.sh demo 200 502. Trace mode prints expanded commands and can expose secrets. If installed, run shellcheck bash-basics.sh check-api.sh for additional static checks.

## Test the issue tracker

### Lesson 8. Set up a local practice environment

Use a Linux lab with Bash, curl and Python 3.12. Open two terminals at the repository root. These examples use the dependencies pinned in fastapi-requirements.txt. Reuse your project's virtual environment if it already exists.

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r fastapi-requirements.txt
python -m unittest -v test_issue_api
```

**What the tests cover** • The project's seven tests exercise the health endpoint, default values, rejected input, updates, deletion, parameter validation and a cross-origin request. They use temporary storage. The test client runs inside Python, so the tests can pass even if no process is listening on the port.

### Lesson 9. Start the lab server in terminal A

```bash
python -m uvicorn issue_api:app --host 127.0.0.1 --port 8000
```

Leave this command running. Uvicorn loads the app object in issue_api.py. The loopback address limits access to the local machine. The live app uses the current user's .fastapi-study directory for data. Use synthetic issues in the lab.

### Lesson 10. Check the live server in terminal B

```bash
source .venv/bin/activate
bash -n check-api.sh
bash check-api.sh
echo "$?"
```

Expect seven passing tests, HTTP 200 for / and /api/v1/issues, and exit code 0. The script discards HTTP bodies so it does not print issue contents. A status check cannot validate the JSON schema or prove that the intended release is running.

**Failure drill** • Stop only your practice server in terminal A with Ctrl+C. Repeat the last two lines in terminal B. Expect a connection error and exit 1 after the tests. Restart the server and repeat to show recovery. If port 8000 is busy, use 9000 in terminal A and PORT=9000 bash check-api.sh in terminal B.

## Read the live check line by line

### Lesson 11. The check-api.sh script

```bash
#!/usr/bin/env bash
# Run against a local lab instance of the FastAPI issue tracker.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
port=${PORT-8000}
if [[ ! $port =~ ^[1-9][0-9]{0,4}$ ]] || (( port > 65535 )); then
    printf 'PORT must be 1 to 65535 without leading zeros.\n' >&2
    exit 2
fi
for tool in python curl; do
    if ! command -v "$tool" >/dev/null; then
        printf 'Missing command: %s\n' "$tool" >&2
        exit 2
    fi
done
if ! python -m unittest -v test_issue_api; then
    printf 'Unit tests failed. Skipping HTTP checks.\n' >&2
    exit 1
fi

check_path() {
    local path=$1 status
    if status=$(curl -q --fail --silent --show-error --noproxy '*' --max-time 5 \
        -o /dev/null -w '%{http_code}' "http://127.0.0.1:$port$path"); then
        if [[ $status == 200 ]]; then
            printf 'PASS  %s  HTTP %s\n' "$path" "$status"
            return 0
        fi
        printf 'Expected HTTP 200 for %s, got %s\n' "$path" "$status" >&2
    else
        local rc=$?
        printf 'Request failed for %s, curl %s, got %s\n' "$path" "$rc" "$status" >&2
    fi
    return 1
}
check_path /
check_path /api/v1/issues
printf 'Unit tests and both HTTP checks passed.\n'
```

**Setup** • The script enters its own folder, validates the port, checks dependencies and runs the existing unit tests. The first condition rejects malformed input before arithmetic evaluation. Both endpoint checks must succeed.

**HTTP** • curl -q ignores the user's curl configuration. --silent hides progress, --show-error keeps diagnostics, --fail rejects HTTP errors such as 502 and --max-time limits the request. The explicit 200 comparison also rejects redirects. The function saves curl's status immediately on failure. Its own return value tells Bash to stop or continue.

## Automate setup and cleanup

### Lesson 12. Run a complete test in one command

From the activated environment run **bash run-api-ci.sh**. It starts a separate server on 127.0.0.1:18080 with a temporary home, checks the API and stops that server. Use a dedicated Linux lab worker. No manual server is required for this exercise.

```bash
#!/usr/bin/env bash
# Use a dedicated Linux lab worker with an unused loopback port.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
export PORT=${PORT-18080}
if [[ ! $PORT =~ ^[1-9][0-9]{0,4}$ ]] || (( PORT > 65535 )); then
    echo 'Invalid PORT' >&2
    exit 2
fi
work=$(mktemp -d)
server_pid=''
cleanup() {
    if [[ -n $server_pid ]]; then
        kill "$server_pid" 2>/dev/null || true
        wait "$server_pid" 2>/dev/null || true
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
HOME="$work" python -m uvicorn issue_api:app --host 127.0.0.1 \
    --port "$PORT" --workers 1 >"$work/server.log" 2>&1 &
server_pid=$!
for attempt in {1..30}; do
    if ! kill -0 "$server_pid" 2>/dev/null; then break; fi
    if grep -q 'Uvicorn running on' "$work/server.log"; then
        bash check-api.sh
        kill -0 "$server_pid"
        echo 'CI lab passed'
        exit 0
    fi
    sleep 0.5
done
echo 'Lab server exited or did not start within 15 seconds.' >&2
tail -n 8 "$work/server.log" >&2
exit 1
```

**Background job** • The ampersand starts a process in the background. $! saves its PID. The loop checks for the expected Uvicorn startup message and the live HTTP checks confirm actual responses. The log message depends on Uvicorn's logging format.

**Cleanup** • The EXIT trap runs when Bash exits normally or through a handled error. The code targets the child it launched and the workspace it created. A hard kill or worker crash can bypass cleanup. In that case inspect the lab worker before trying again.

## Use the result in operations

### Lesson 13. Nagios and Jenkins use different conventions

| Result | Nagios plugin | Bash checks in this lab |
|---|---|---|
| 0 | OK | All required checks passed |
| 1 | WARNING | Test or endpoint check failed |
| 2 | CRITICAL | Invalid input or a missing required tool |
| 3 | UNKNOWN | No special meaning defined here |

A normal Jenkins sh step fails on a nonzero exit. If a team allows a Nagios warning, use returnStatus and explicitly map the result to the agreed action. Do not add a blanket fallback that turns every failed release into success. A check that also runs a full unit suite belongs in CI, not in a frequent production polling loop.

### Lesson 14. Troubleshoot from the first failure

**Command not found** • Check command -v python and command -v curl. A CI worker can use a different PATH from your terminal. Confirm the virtual environment is active in the same shell step.

**Tests pass but requests fail** • Check ss -lntp and the selected port. A connection refusal usually indicates no listener at that address. An HTTP 502 means something answered, often a gateway that could not reach a working upstream. Compare the proxy and application logs before deciding.

**Address already in use** • Identify the owner of the port. Choose another unused lab port instead of stopping an unrelated service. Try PORT=18090 bash run-api-ci.sh.

**TestClient warning** • The pinned dependencies can print an httpx deprecation warning. Record it as maintenance work. Test dependency upgrades in a separate change.

### Interview exercise

Explain why the script rejects a 302 from an API route that should return a JSON list. Then describe one limitation of checking only status 200. A redirected response can hide a login page, and a 200 can still carry the wrong body. A useful extension is a separate JSON contract test.

**Next practical topic** • Follow DEVOPS-LINUX-DOCKER-JENKINS.md to package this API, test the container and wire the commands into a Jenkins pipeline.

## Interview questions • Bash basics

1. **What is Bash?** A command interpreter and scripting language that coordinates programs through arguments, files, streams and exit statuses.
2. **Why use a shebang?** It selects the interpreter for direct execution. Explicitly starting a script with bash uses that interpreter.
3. **Why quote variables?** Double quotes preserve spaces and prevent wildcard expansion of a variable's value in normal command arguments.
4. **What does shift do?** It removes leading positional arguments. The next argument becomes $1.
5. **What is the difference between $@ and $*?** In double quotes, "$@" preserves each argument separately. "$*" joins them into one word using the first IFS character.
6. **What does command substitution do?** The form $(command) captures standard output and strips trailing newline characters.
7. **What does an if statement test?** It runs a command or compound test. A zero exit status selects the success branch.
8. **How do you compare numbers?** Use an arithmetic condition such as (( count > 3 )). Validate external input before using arithmetic.
9. **When should you use an array?** When a list must keep its separate elements, such as arguments containing spaces or a command with options.
10. **What is the difference between return and exit?** Return finishes a function or sourced script. Exit ends the current shell environment.

### Practice without looking

Write a five-line check that reads the first argument, prints it if present and exits 2 when it is missing. Test with no argument and a quoted two-word name.

```bash
if [[ -z ${1:-} ]]; then
    printf 'Provide a service name\n' >&2
    exit 2
fi
printf 'Service: %s\n' "$1"
```

## Interview questions • Automation

11. **Why save $? immediately?** Every subsequent command can replace the exit status that you meant to inspect.
12. **Why use pipefail?** A successful final filter can otherwise obscure an earlier failure in the same pipeline.
13. **Why handle failures explicitly with set -e enabled?** Conditional contexts change how errexit behaves. Explicit handling lets you explain the failure and return an appropriate code.
14. **What does 2>&1 do?** It points standard error at the current standard output destination. Redirection order matters.
15. **Why use a timeout?** A stalled request can tie up a CI worker. Set a request deadline and a separate overall job limit.
16. **Why use mktemp -d?** It creates a unique temporary directory, reducing collisions between concurrent runs.
17. **What is idempotence?** Running the same action repeatedly leaves the intended state unchanged. Checking current state before creating a resource can help.
18. **How do you avoid leaking credentials?** Use scoped credentials, avoid tracing secret-bearing commands and keep sensitive data out of build logs.
19. **How do you run the same script in Jenkins?** Keep it in Git and call bash from a shell step on a prepared worker. Check the exit status and preserve useful diagnostics.
20. **When would you switch from Bash to Python?** Use Python when nested data, extensive error handling, reusable application logic or complex tests make shell code hard to maintain.

### Read further

- [Bash reference manual](https://www.gnu.org/software/bash/manual/bash.html)
- [curl command reference](https://curl.se/docs/manpage.html)
- [Nagios plugin return codes](https://nagios-plugins.org/doc/guidelines.html)
- [Jenkins shell step and returnStatus](https://www.jenkins.io/doc/pipeline/steps/workflow-durable-task-step/)

