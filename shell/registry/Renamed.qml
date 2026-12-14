import QtQuick

// An old key that is only a key's earlier name: the same default and the
// same rule as the key `to`, which replaced it. While it is set (away from
// that default), its value wins over `to`'s, with a warning.
Key {
    // The key it is the old name of
    required property Key to

    replacedBy: to.key
    value: to.value
    oneOf: to.oneOf
    min: to.min
    max: to.max
    integer: to.integer
    element: to.element
    nonEmpty: to.nonEmpty
    color: to.color
    pattern: to.pattern
    hint: to.hint
    among: to.among
    field: to.field
    each: to.each
    whole: to.whole
    unit: to.unit
}
