import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:issel_code_widgets/issel_app.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../domain/traceability_repository.dart';

class TraceabilityController extends IsselController {
  TraceabilityController(
    this._repository,
    this._workspaceKey, {
    this._serverUnavailable,
    required this._canResume,
  }) {
    _serverUnavailable?.addListener(_connectionChanged);
  }

  final TraceabilityRepository _repository;
  final String _workspaceKey;
  final ValueListenable<bool>? _serverUnavailable;
  final bool Function() _canResume;
  DateTime? date;
  TraceFilters filters = (verdict: null, scan: null);
  TracePage? page;
  AppFailure? pageFailure;
  TraceInspection? selected;
  TraceDetail? detail;
  String? detailError;
  Uint8List? image;
  String? imageError;
  bool loadingPage = false;
  bool loadingImage = false;
  bool _daySelected = false;
  int _offset = 0;
  int _pageRevision = 0;
  int _detailRevision = 0;

  bool get _offline => _serverUnavailable?.value == true;
  bool get canSelectDate => !isDisposed && !_offline && !loadingPage;
  bool get canFilter => canSelectDate && _daySelected;

  TraceDay? get _day {
    final selectedDate = date;
    if (selectedDate == null) return null;
    return (
      workspaceKey: _workspaceKey,
      date: selectedDate.toIso8601String().split('T').first,
    );
  }

  Future<void> selectDate(DateTime value) async {
    if (!canSelectDate) return;
    date = value;
    _daySelected = false;
    await _loadPage(0);
  }

  Future<void> applyFilters(TraceFilters value) async {
    if (!canFilter) return;
    filters = value;
    await _loadPage(0);
  }

  Future<void> retry() => _loadPage(_offset);

  Future<void> changePage(int direction) async {
    final current = page;
    if (!canFilter || current == null) return;
    final offset = current.offset + direction * current.limit;
    if (offset >= 0 && (direction < 0 || offset < current.total)) {
      await _loadPage(offset);
    }
  }

  Future<void> _loadPage(int offset) async {
    final day = _day;
    if (!canSelectDate || day == null) return;
    final revision = ++_pageRevision;
    _offset = offset;
    loadingPage = true;
    page = null;
    pageFailure = null;
    _clearDetail();
    notifyIfActive();
    try {
      var reselected = false;
      while (!isDisposed && revision == _pageRevision) {
        if (!_daySelected) {
          final result = await _repository.selectDay(day);
          if (isDisposed || revision != _pageRevision) return;
          if (result case AppError(:final failure)) {
            pageFailure = failure;
            return;
          }
          _daySelected = true;
        }
        final result = await _repository.loadPage(
          day,
          offset: _offset,
          filters: filters,
        );
        if (isDisposed || revision != _pageRevision) return;
        switch (result) {
          case AppSuccess(:final value):
            page = value;
            return;
          case AppError(:final failure):
            if (_selectionChanged(failure) || failure.code == 'not_found') {
              _daySelected = false;
              _offset = 0;
              if (!reselected) {
                reselected = true;
                continue;
              }
            }
            pageFailure = failure;
            return;
        }
      }
    } finally {
      if (!isDisposed && revision == _pageRevision) {
        loadingPage = false;
        notifyIfActive();
      }
    }
  }

  Future<void> openInspection(TraceInspection inspection) async {
    final day = _day;
    if (!canFilter || day == null || page?.items.contains(inspection) != true) {
      return;
    }
    _clearDetail();
    final revision = _detailRevision;
    selected = inspection;
    notifyIfActive();
    final result = await _repository.loadInspection(day, inspection.id);
    if (isDisposed || revision != _detailRevision) return;
    switch (result) {
      case AppError(:final failure):
        if (_selectionChanged(failure)) {
          await _reloadSelection();
          return;
        }
        detailError = failure.code == 'not_found'
            ? 'La inspección ya no está disponible.'
            : failure.message;
        notifyIfActive();
      case AppSuccess(:final value):
        detail = value;
        loadingImage = value.inspection.hasImage;
        notifyIfActive();
        if (value.inspection.hasImage) {
          await _loadImage(day, inspection.id, revision);
        }
    }
  }

  Future<void> _loadImage(TraceDay day, int id, int revision) async {
    final result = await _repository.loadImage(day, id);
    if (isDisposed || revision != _detailRevision) return;
    loadingImage = false;
    switch (result) {
      case AppSuccess(:final value):
        image = value;
      case AppError(:final failure):
        if (_selectionChanged(failure)) {
          await _reloadSelection();
          return;
        }
        imageError = failure.code == 'not_found'
            ? 'Imagen no disponible'
            : failure.message;
    }
    notifyIfActive();
  }

  static bool _selectionChanged(AppFailure failure) =>
      failure.code == 'trace_context_changed' ||
      failure.code == 'conflict_error';

  Future<void> _reloadSelection() {
    _daySelected = false;
    return _loadPage(0);
  }

  void _clearDetail() {
    _detailRevision++;
    selected = null;
    detail = null;
    detailError = null;
    image = null;
    imageError = null;
    loadingImage = false;
  }

  void _connectionChanged() {
    if (_offline) {
      _pageRevision++;
      _daySelected = false;
      loadingPage = false;
      page = null;
      pageFailure = null;
      _clearDetail();
      notifyIfActive();
    } else if (_canResume()) {
      unawaited(_loadPage(0));
      notifyIfActive();
    }
  }

  @override
  void dispose() {
    _serverUnavailable?.removeListener(_connectionChanged);
    super.dispose();
  }
}
