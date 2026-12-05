package com.adera.controller;

import com.adera.model.*;
import com.adera.service.*;
import com.adera.util.*;
import com.fasterxml.jackson.annotation.JsonProperty;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import java.io.IOException;
import java.util.*;

/** One place that turns failures into safe messages. Nothing here echoes user content. */
@org.springframework.web.bind.annotation.RestControllerAdvice
public class ApiErrors {
    @ExceptionHandler(Refused.class)
    ResponseEntity<Map<String, String>> refused(Refused r) {
        return ResponseEntity.status(r.locked ? 429 : 403).body(Map.of("error", r.getMessage()));
    }
    @ExceptionHandler(org.springframework.web.multipart.MaxUploadSizeExceededException.class)
    ResponseEntity<Map<String, String>> tooBig(Exception e) {
        return ResponseEntity.status(413).body(Map.of("error", "This recording is too large to save"));
    }
    @ExceptionHandler({org.springframework.http.converter.HttpMessageNotReadableException.class, NumberFormatException.class,
            org.springframework.web.multipart.MultipartException.class, org.springframework.web.bind.MissingServletRequestParameterException.class,
            org.springframework.web.multipart.support.MissingServletRequestPartException.class})
    ResponseEntity<Map<String, String>> bad(Exception e) { return ResponseEntity.badRequest().body(Map.of("error", "Bad request")); }
}
