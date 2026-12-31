# Testing Patterns Across Frameworks

Load this file when you need the TDD patterns from the main skill (AAA,
DAMP over DRY, real-implementation-over-mock, descriptive naming) expressed
in a specific framework's idiom, or a concrete cross-framework anti-pattern
to point to during review.

The concepts are framework-agnostic; only the syntax changes.

---

## Java — JUnit 5 + AssertJ

See also `test-quality` (`04-testing-test-quality`) and `spring-boot-testing`
(`04-testing-spring-boot-testing`) for deeper Java/Spring coverage.

### Arrange-Act-Assert + Descriptive Naming

```java
@Test
void marksOverdueTasksWhenDeadlineHasPassed() {
    // Arrange
    Task task = Task.builder()
        .title("Test")
        .deadline(LocalDate.of(2025, 1, 1))
        .build();

    // Act
    OverdueResult result = overdueChecker.check(task, LocalDate.of(2025, 1, 2));

    // Assert
    assertThat(result.isOverdue()).isTrue();
}
```

### Parameterized Tests (one behavior, many inputs)

```java
@ParameterizedTest
@ValueSource(strings = {"", "   ", "\t"})
void rejectsBlankTitles(String blankTitle) {
    assertThatThrownBy(() -> Task.create(blankTitle))
        .isInstanceOf(IllegalArgumentException.class)
        .hasMessage("Title is required");
}
```

### Fakes Over Mocks (in-memory repository)

```java
class InMemoryTaskRepository implements TaskRepository {
    private final Map<String, Task> store = new HashMap<>();

    @Override
    public Task save(Task task) { store.put(task.getId(), task); return task; }

    @Override
    public Optional<Task> findById(String id) { return Optional.ofNullable(store.get(id)); }
}

// Test uses the fake, not Mockito — asserts on real behavior of the service
// composed with a real (in-memory) repository, not on verify(mock).method() calls.
```

### Anti-Pattern: Interaction Testing Instead of State Testing

```java
// Bad — breaks on refactor even when behavior is unchanged
verify(taskRepository).save(argThat(t -> t.getStatus() == Status.COMPLETED));

// Good — asserts on the outcome
Task completed = taskService.completeTask(task.getId());
assertThat(completed.getStatus()).isEqualTo(Status.COMPLETED);
assertThat(completed.getCompletedAt()).isNotNull();
```

---

## Python — pytest

### Arrange-Act-Assert + Fixtures

```python
@pytest.fixture
def task():
    return create_task(title="Test", deadline=date(2025, 1, 1))

def test_marks_overdue_tasks_when_deadline_has_passed(task):
    result = check_overdue(task, today=date(2025, 1, 2))
    assert result.is_overdue is True
```

### Parametrize (one behavior, many inputs)

```python
@pytest.mark.parametrize("blank_title", ["", "   ", "\t"])
def test_rejects_blank_titles(blank_title):
    with pytest.raises(ValueError, match="Title is required"):
        create_task(title=blank_title)
```

### Fakes Over Mocks

```python
class InMemoryTaskRepository:
    def __init__(self):
        self._store: dict[str, Task] = {}

    def save(self, task: Task) -> Task:
        self._store[task.id] = task
        return task

    def find_by_id(self, task_id: str) -> Task | None:
        return self._store.get(task_id)

# Compose the service with the fake repo; assert on returned/persisted state,
# not on mock.assert_called_with(...).
```

### Anti-Pattern: Over-Mocking

```python
# Bad — tests that the code calls the DB a certain way, not what it does
mock_db.execute.assert_called_with("UPDATE tasks SET status = 'completed'")

# Good — tests the outcome through the real (or fake) repository
completed = task_service.complete_task(task.id)
assert completed.status == "completed"
assert completed.completed_at is not None
```

---

## TypeScript/JavaScript — Vitest / Jest

Covered in depth in the main skill file (`SKILL.md`) — summary here for
cross-reference:

```typescript
it('marks overdue tasks when deadline has passed', () => {
  const task = createTask({ title: 'Test', deadline: new Date('2025-01-01') });
  const result = checkOverdue(task, new Date('2025-01-02'));
  expect(result.isOverdue).toBe(true);
});
```

### Anti-Pattern: Snapshot Abuse

```typescript
// Bad — a 200-line snapshot nobody actually reviews on change
expect(renderedPage).toMatchSnapshot();

// Good — assert the specific properties the test cares about
expect(screen.getByRole('heading')).toHaveTextContent('Task list');
expect(screen.getAllByRole('listitem')).toHaveLength(3);
```

---

## Go — `testing` + Table-Driven Tests

Go's idiom for "one behavior, many inputs" is the table-driven test, not a
parametrize decorator:

```go
func TestRejectsBlankTitles(t *testing.T) {
    cases := []struct {
        name  string
        title string
    }{
        {"empty string", ""},
        {"only spaces", "   "},
        {"only tab", "\t"},
    }

    for _, tc := range cases {
        t.Run(tc.name, func(t *testing.T) {
            _, err := CreateTask(tc.title)
            if err == nil {
                t.Fatalf("expected error for title %q, got nil", tc.title)
            }
        })
    }
}
```

### Fakes Over Mocks (interface + in-memory implementation)

```go
type InMemoryTaskRepository struct {
    store map[string]Task
}

func (r *InMemoryTaskRepository) Save(t Task) Task {
    r.store[t.ID] = t
    return t
}

func (r *InMemoryTaskRepository) FindByID(id string) (Task, bool) {
    t, ok := r.store[id]
    return t, ok
}
```

---

## C# — xUnit

### Arrange-Act-Assert + Theory (parametrized)

```csharp
[Theory]
[InlineData("")]
[InlineData("   ")]
[InlineData("\t")]
public void RejectsBlankTitles(string blankTitle)
{
    var act = () => Task.Create(blankTitle);
    act.Should().Throw<ArgumentException>().WithMessage("Title is required*");
}

[Fact]
public void MarksOverdueTasksWhenDeadlineHasPassed()
{
    var task = new TaskBuilder().WithDeadline(new DateOnly(2025, 1, 1)).Build();
    var result = _overdueChecker.Check(task, new DateOnly(2025, 1, 2));
    result.IsOverdue.Should().BeTrue();
}
```

---

## Cross-Framework Anti-Pattern Summary

| Anti-Pattern | Java | Python | TS/JS | Go | C# |
|---|---|---|---|---|---|
| Interaction testing over state testing | `verify(mock)...` instead of asserting the returned object | `mock.assert_called_with(...)` instead of asserting the return value | `toHaveBeenCalledWith` instead of asserting output | Asserting a spy was called instead of the returned value | `mock.Verify(...)` instead of `result.Should().Be(...)` |
| Testing framework/library code | Testing that `ArrayList.add()` adds an item | Testing that `list.append()` works | Testing that `Array.prototype.map` works | Testing the stdlib | Testing that LINQ works |
| No test isolation | Shared mutable static state across `@Test` methods | Shared module-level state without fixture teardown | Shared `describe`-level mutable state | Package-level `var` mutated across `t.Run` cases | Shared `static` state across `[Fact]` methods |
| Flaky timing-based assertions | `Thread.sleep()` then assert | `time.sleep()` then assert | `setTimeout` then assert | `time.Sleep()` then assert | `Thread.Sleep()` then assert |

Fix for the timing row, in every framework: assert on a deterministic
condition (a callback firing, a state transition, a polled condition with a
timeout) instead of sleeping a fixed duration and hoping it was long enough.
