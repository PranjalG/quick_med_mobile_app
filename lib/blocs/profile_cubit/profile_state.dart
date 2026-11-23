import 'package:equatable/equatable.dart';
import 'package:quick_med/services/profile_service.dart';

abstract class ProfileState extends Equatable {
  const ProfileState();

  @override
  List<Object?> get props => [];
}

class ProfileInitial extends ProfileState {}

class ProfileLoading extends ProfileState {}

class ProfileLoaded extends ProfileState {
  final UserProfile profile;

  const ProfileLoaded({required this.profile});

  @override
  List<Object?> get props => [profile];
}

class ProfileUpdating extends ProfileState {
  /// The profile being saved, so screens can keep showing it while the save
  /// runs instead of falling back to an empty state.
  final UserProfile? profile;

  const ProfileUpdating({this.profile});

  @override
  List<Object?> get props => [profile];
}

class ProfileUpdateSuccess extends ProfileState {
  final UserProfile profile;

  /// Whether the change reached Supabase. Anything but `synced` means it is
  /// only on this phone, so server features (e.g. checkout) do not see it yet.
  final ProfileSyncStatus syncStatus;

  const ProfileUpdateSuccess({
    required this.profile,
    this.syncStatus = ProfileSyncStatus.synced,
  });

  bool get savedToServer => syncStatus == ProfileSyncStatus.synced;

  @override
  List<Object?> get props => [profile, syncStatus];
}

class ProfileError extends ProfileState {
  final String message;

  const ProfileError({required this.message});

  @override
  List<Object?> get props => [message];
}
