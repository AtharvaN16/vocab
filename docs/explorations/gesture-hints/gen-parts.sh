#!/bin/sh
# Copies the real SwiftUI parts out of the app so the renderer draws them exactly.
A=../../../app/Vocab
{
  sed -n '1,48p' $A/AISparkle.swift
  sed -n '/^nonisolated struct SparkleShape/,$p' $A/AISparkle.swift
  sed '1d' $A/CollectMotif.swift
  sed -n '/^enum Accent/,/^enum CollectionColor/p' $A/Theme.swift | sed '$d' | sed 's/nonisolated private func/nonisolated func/'
  sed -n '/^private struct ToastView/,/^private extension AnyTransition/p' $A/Toast.swift | sed '$d' \
    | sed 's/^private struct ToastView/struct ToastView/' \
    | sed 's/    let text: String/    var glyph = "checkmark"\n    let text: String/' \
    | sed 's/Image(systemName: "checkmark")/Image(systemName: glyph)/'
} > parts.swift
