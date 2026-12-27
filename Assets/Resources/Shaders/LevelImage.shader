Shader "Vector/Level Image"
{
    Properties
    {
        [PerRendererData] _MainTex ("Sprite Texture", 2D) = "white" {}
        _MaskTex ("Mask", 2D) = "white" {}
        _NormalMap ("Normal Map", 2D) = "bump" {}
        [HideInInspector] _Color ("Tint", Color) = (1,1,1,1)
    }

    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "RenderPipeline"="UniversalPipeline" "DisableBatching"="True" }
        Blend SrcAlpha OneMinusSrcAlpha, One OneMinusSrcAlpha
        Cull Off
        ZWrite Off

        Pass
        {
            Tags { "LightMode"="Universal2D" }
            HLSLPROGRAM
            #pragma vertex LevelVertex
            #pragma fragment LevelFragment
            #pragma multi_compile_instancing

            #include "Packages/com.unity.render-pipelines.universal/Shaders/2D/Include/Core2D.hlsl"

            #include_with_pragmas "Packages/com.unity.render-pipelines.universal/Shaders/2D/Include/ShapeLightShared.hlsl"

            struct Attributes
            {
                COMMON_2D_INPUTS
                half4 color : COLOR;
            };

            struct Varyings
            {
                COMMON_2D_LIT_OUTPUTS
                half4 color : COLOR;
            };

            #include "Packages/com.unity.render-pipelines.universal/Shaders/2D/Include/Lit2DCommon.hlsl"

            CBUFFER_START(UnityPerMaterial)
                half4 _Color;
                float4 _MainTex_TexelSize;
            CBUFFER_END

            Varyings LevelVertex(Attributes input)
            {
                UNITY_SETUP_INSTANCE_ID(input);
                SetUpSpriteInstanceProperties();
                float2 flip = unity_SpriteProps.xy;
                input.positionOS = UnityFlipSprite(input.positionOS, flip);
                Varyings output = CommonLitVertex(input);
                output.color = input.color * _Color * unity_SpriteColor;

                // Only straight edges share a pixel grid. Keep rotated and skewed art untouched.
                float2 halfScreen = _ScaledScreenParams.xy * 0.5;
                float2x2 axes = (float2x2)UNITY_MATRIX_MVP;
                float2 dx = axes._m00_m10 * halfScreen * flip.x * _MainTex_TexelSize.z;
                float2 dy = axes._m01_m11 * halfScreen * flip.y * _MainTex_TexelSize.w;
                if (unity_OrthoParams.w > 0 && min(abs(dx.x) + abs(dy.y), abs(dx.y) + abs(dy.x)) < 0.001 &&
                    min(dot(dx, dx), dot(dy, dy)) > 0.0001)
                {
                    float2 pixel = (output.positionCS.xy + 1.0) * halfScreen;
                    // Stay off half-pixel ties. Opaque tiles get a small allowance for far-away layers.
                    float2 outward = sign(dx * (input.uv.x - 0.5) + dy * (input.uv.y - 0.5));
                    float2 guard = output.color.a >= 1.0 ? outward / 64.0 : 0.0;
                    float2 offset = floor(pixel + (0.5 - 1.0 / 32.0) + guard) - pixel;
                    output.positionCS.xy += offset / halfScreen;

                    output.lightingUV = ComputeScreenPos(output.positionCS).xy;

                    // Align coverage without making the texture jump as the camera pans.
                    output.uv += float2(dot(offset, dx) / dot(dx, dx), dot(offset, dy) / dot(dy, dy));
                }
                return output;
            }

            half4 LevelFragment(Varyings input) : SV_Target
            {
                return CommonLitFragment(input, input.color);
            }
            ENDHLSL
        }
    }
}
