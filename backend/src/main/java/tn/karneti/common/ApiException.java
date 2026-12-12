package tn.karneti.common;

import java.util.Map;

/** Business error rendered as RFC 9457 Problem Details with a stable code. */
public class ApiException extends RuntimeException {

    private final int status;
    private final String code;
    private final Map<String, Object> properties;

    public ApiException(int status, String code, String detail) {
        this(status, code, detail, Map.of());
    }

    public ApiException(int status, String code, String detail, Map<String, Object> properties) {
        super(detail);
        this.status = status;
        this.code = code;
        this.properties = properties;
    }

    public int status() { return status; }
    public String code() { return code; }
    public Map<String, Object> properties() { return properties; }
}
