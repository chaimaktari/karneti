package tn.karneti.common;

/** Lifecycle of a client operation: local only, accepted by the server, or refused. */
public enum SyncStatus { PENDING, CONFIRMED, REJECTED }
