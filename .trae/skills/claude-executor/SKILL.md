---
name: "claude-executor"
description: "Executes batch file modifications and build commands from claude_instructions.md. Invoke when user says 'run executor', 'execute instructions', or wants to apply code changes from a diff file."
---

# Claude Executor

Automated executor that reads instruction files, applies code diffs, runs build commands, and reports results.

## Trigger

Invoke this skill when:
- User says "run executor", "execute instructions", or "run claude instructions"
- User wants to apply batch code changes from a file
- User wants to automate build/test cycles

## Working Directory

`D:\BigModel\legado_windows`

## Input File

`D:\BigModel\legado_windows\claude_instructions.md`

## Output File

`D:\BigModel\legado_windows\claude_result.md`

## Execution Flow

### Step 1: Read Instructions

Read `D:\BigModel\legado_windows\claude_instructions.md` and parse all blocks.

### Step 2: Parse Diff Blocks

Look for patterns like:

```markdown
## 修改文件: lib/xxx/xxx.dart

```diff
- old code line
+ new code line
```
```

For each block:
1. Extract the file path after `## 修改文件:`
2. Read the original file content
3. Apply the diff: remove `-` lines, add `+` lines in order
4. Save the modified file

### Step 3: Parse Command Blocks

Look for patterns like:

```markdown
## 执行命令: flutter xxx
```

For each block:
1. Extract the command after `## 执行命令:`
2. Execute the command in `D:\BigModel\legado_windows`
3. Capture stdout and stderr

### Step 4: Write Results

Write to `D:\BigModel\legado_windows\claude_result.md`:

```markdown
## 状态: 成功/失败

## 输出:
<full build log>
```

### Step 5: Retry on Failure

If build fails:
1. Read the error output
2. Analyze the error (syntax errors, missing imports, type errors)
3. Fix the problematic file(s)
4. Re-run the build command
5. Update `claude_result.md` with:
   - What was fixed
   - New build output
6. Repeat up to 3 times maximum

## Diff Application Rules

- Lines starting with `-` should be removed from the original
- Lines starting with `+` should be inserted at that position
- Lines without prefix remain unchanged
- Context lines (no prefix) help locate the position
- If exact match fails, try fuzzy matching (ignore whitespace)
- Preserve original file encoding (UTF-8)

## Error Handling

- If `claude_instructions.md` does not exist, report error and stop
- If a file path in diff block is not found, report error and skip that block
- If a command fails, capture error output for retry logic
- Maximum 3 retry attempts for build failures

## Example Usage

User: "Run executor"
Assistant: 
1. Read `claude_instructions.md`
2. Apply all diffs
3. Run all commands
4. Write results to `claude_result.md`
5. If failed, fix and retry (up to 3 times)
6. Report final status to user
