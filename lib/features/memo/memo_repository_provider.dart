import 'package:commonplant_frontend/core/network/api_client.dart';
import 'package:commonplant_frontend/features/memo/data/datasources/memo_remote_data_source.dart';
import 'package:commonplant_frontend/features/memo/data/repositories/memo_repository.dart';
import 'package:commonplant_frontend/features/memo/domain/repositories/memo_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final memoRepositoryProvider = Provider<MemoRepository>(
  (ref) => MemoRepositoryImpl(MemoRemoteDataSource(ref.watch(dioProvider))),
);
